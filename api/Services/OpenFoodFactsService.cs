using System.Globalization;
using System.Text.Json;
using System.Text.RegularExpressions;
using LocalApi.Models;

namespace LocalApi.Services;

public partial class OpenFoodFactsService(HttpClient httpClient, ILogger<OpenFoodFactsService> logger)
{
    private const string Fields =
        "code,product_name,product_name_pl,brands,nutriments,serving_size,serving_quantity";

    public async Task<OpenFoodFactsProductDto?> GetByBarcodeAsync(
        string rawBarcode,
        CancellationToken ct = default)
    {
        var barcode = rawBarcode.Trim();
        if (string.IsNullOrWhiteSpace(barcode))
        {
            return null;
        }

        var url =
            $"https://world.openfoodfacts.org/api/v2/product/{Uri.EscapeDataString(barcode)}?fields={Fields}";

        try
        {
            using var response = await httpClient.GetAsync(url, ct);
            if (!response.IsSuccessStatusCode)
            {
                return null;
            }

            await using var stream = await response.Content.ReadAsStreamAsync(ct);
            using var doc = await JsonDocument.ParseAsync(stream, cancellationToken: ct);
            var root = doc.RootElement;

            if (root.TryGetProperty("status", out var statusEl))
            {
                var status = statusEl.ValueKind switch
                {
                    JsonValueKind.Number => statusEl.GetInt32(),
                    JsonValueKind.String => int.TryParse(statusEl.GetString(), out var s) ? s : 0,
                    _ => 0
                };
                if (status != 1)
                {
                    return null;
                }
            }

            if (!root.TryGetProperty("product", out var productEl) ||
                productEl.ValueKind != JsonValueKind.Object)
            {
                return null;
            }

            return ParseProduct(productEl, fallbackBarcode: barcode);
        }
        catch (Exception ex)
        {
            logger.LogWarning(ex, "Open Food Facts barcode lookup failed for {Barcode}", barcode);
            return null;
        }
    }

    public async Task<List<OpenFoodFactsProductDto>> SearchAsync(
        string rawQuery,
        int pageSize = 20,
        CancellationToken ct = default)
    {
        var query = rawQuery.Trim();
        if (string.IsNullOrWhiteSpace(query))
        {
            return [];
        }

        // Direct barcode shortcut when user enters an EAN-8 / UPC / EAN-13 code
        if (IsLikelyBarcode(query))
        {
            var single = await GetByBarcodeAsync(query, ct);
            if (single != null)
            {
                return [single];
            }
        }

        var clampedSize = Math.Clamp(pageSize, 1, 40);

        // 1. Primary modern Search-a-licious endpoint
        var searchALiciousUrl =
            $"https://search.openfoodfacts.org/search?q={Uri.EscapeDataString(query)}&page_size={clampedSize}&fields={Fields}";

        var results = await TryFetchSearchListAsync(searchALiciousUrl, "hits", ct);
        if (results != null)
        {
            return results;
        }

        // 2. Fallback to regional v1 search endpoint
        var fallbackUrl =
            $"https://pl.openfoodfacts.org/cgi/search.pl?search_terms={Uri.EscapeDataString(query)}&search_simple=1&action=process&json=1&page_size={clampedSize}&fields={Fields}";

        return await TryFetchSearchListAsync(fallbackUrl, "products", ct) ?? [];
    }

    private async Task<List<OpenFoodFactsProductDto>?> TryFetchSearchListAsync(
        string url,
        string arrayProperty,
        CancellationToken ct)
    {
        try
        {
            using var response = await httpClient.GetAsync(url, ct);
            if (!response.IsSuccessStatusCode)
            {
                logger.LogWarning("Open Food Facts returned {StatusCode} for {Url}", response.StatusCode, url);
                return null;
            }

            await using var stream = await response.Content.ReadAsStreamAsync(ct);
            using var doc = await JsonDocument.ParseAsync(stream, cancellationToken: ct);
            var root = doc.RootElement;

            if (!root.TryGetProperty(arrayProperty, out var itemsEl) ||
                itemsEl.ValueKind != JsonValueKind.Array)
            {
                return null;
            }

            var list = new List<OpenFoodFactsProductDto>();
            foreach (var item in itemsEl.EnumerateArray())
            {
                if (item.ValueKind != JsonValueKind.Object) continue;
                var parsed = ParseProduct(item);
                if (parsed != null)
                {
                    list.Add(parsed);
                }
            }

            return list;
        }
        catch (Exception ex)
        {
            logger.LogWarning(ex, "Open Food Facts search failed for {Url}", url);
            return null;
        }
    }

    private static OpenFoodFactsProductDto? ParseProduct(
        JsonElement item,
        string? fallbackBarcode = null)
    {
        var name = GetString(item, "product_name_pl");
        if (string.IsNullOrWhiteSpace(name))
        {
            name = GetString(item, "product_name");
        }

        if (string.IsNullOrWhiteSpace(name))
        {
            return null;
        }

        var barcode = GetString(item, "code") ?? fallbackBarcode;
        var brand = GetBrandString(item);

        decimal kcal = 0m;
        decimal protein = 0m;
        decimal carbs = 0m;
        decimal fats = 0m;
        decimal? fiber = null;
        decimal? sugar = null;

        if (item.TryGetProperty("nutriments", out var nutriments) &&
            nutriments.ValueKind == JsonValueKind.Object)
        {
            var rawKcal = GetDecimal(nutriments, "energy-kcal_100g")
                          ?? GetDecimal(nutriments, "energy-kcal");
            if (!rawKcal.HasValue)
            {
                var kj = GetDecimal(nutriments, "energy-kj_100g")
                         ?? GetDecimal(nutriments, "energy_100g");
                if (kj.HasValue)
                {
                    rawKcal = kj.Value / 4.184m;
                }
            }

            kcal = ClampMacro(rawKcal ?? 0m, max: 9999m);
            protein = ClampMacro(GetDecimal(nutriments, "proteins_100g") ?? GetDecimal(nutriments, "proteins") ?? 0m, max: 100m);
            carbs = ClampMacro(GetDecimal(nutriments, "carbohydrates_100g") ?? GetDecimal(nutriments, "carbohydrates") ?? 0m, max: 100m);
            fats = ClampMacro(GetDecimal(nutriments, "fat_100g") ?? GetDecimal(nutriments, "fat") ?? 0m, max: 100m);

            var rawFiber = GetDecimal(nutriments, "fiber_100g") ?? GetDecimal(nutriments, "fiber");
            if (rawFiber.HasValue)
            {
                fiber = ClampMacro(rawFiber.Value, max: 100m);
            }

            var rawSugar = GetDecimal(nutriments, "sugars_100g") ?? GetDecimal(nutriments, "sugars");
            if (rawSugar.HasValue)
            {
                sugar = ClampMacro(rawSugar.Value, max: 100m);
            }
        }

        var servingLabel = GetString(item, "serving_size");
        var servingGrams = GetDecimal(item, "serving_quantity") ?? ParseGramsFromLabel(servingLabel);
        if (servingGrams is <= 0m or > 5000m)
        {
            servingGrams = null;
        }
        else if (servingGrams.HasValue)
        {
            servingGrams = Math.Round(servingGrams.Value, 2);
        }

        return new OpenFoodFactsProductDto(
            Barcode: Truncate(barcode, 255),
            Name: Truncate(name.Trim(), 255)!,
            Brand: Truncate(brand, 255),
            CaloriesPer100g: kcal,
            ProteinPer100g: protein,
            CarbsPer100g: carbs,
            FatsPer100g: fats,
            FiberPer100g: fiber,
            SugarPer100g: sugar,
            ServingSizeLabel: Truncate(servingLabel, 120),
            ServingQuantityGrams: servingGrams,
            ExistingFoodItemId: null
        );
    }

    private static bool IsLikelyBarcode(string input)
        => input.Length is >= 8 and <= 14 && input.All(char.IsDigit);

    private static decimal ClampMacro(decimal value, decimal max)
        => Math.Round(Math.Clamp(value, 0m, max), 2);

    private static string? Truncate(string? value, int maxLen)
    {
        if (string.IsNullOrWhiteSpace(value)) return null;
        var trimmed = value.Trim();
        return trimmed.Length <= maxLen ? trimmed : trimmed[..maxLen];
    }

    private static string? GetString(JsonElement obj, string prop)
    {
        if (!obj.TryGetProperty(prop, out var el)) return null;
        return el.ValueKind switch
        {
            JsonValueKind.String => el.GetString(),
            JsonValueKind.Number => el.GetRawText(),
            _ => null
        };
    }

    private static string? GetBrandString(JsonElement obj)
    {
        if (!obj.TryGetProperty("brands", out var el)) return null;
        if (el.ValueKind == JsonValueKind.String)
        {
            var s = el.GetString();
            if (string.IsNullOrWhiteSpace(s)) return null;
            return s.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)
                .FirstOrDefault();
        }
        if (el.ValueKind == JsonValueKind.Array)
        {
            foreach (var item in el.EnumerateArray())
            {
                if (item.ValueKind == JsonValueKind.String && !string.IsNullOrWhiteSpace(item.GetString()))
                {
                    return item.GetString()!.Trim();
                }
            }
        }
        return null;
    }

    private static decimal? GetDecimal(JsonElement obj, string prop)
    {
        if (!obj.TryGetProperty(prop, out var el)) return null;
        if (el.ValueKind == JsonValueKind.Number && el.TryGetDecimal(out var d))
        {
            return d;
        }
        if (el.ValueKind == JsonValueKind.String)
        {
            var raw = el.GetString()?.Trim().Replace(',', '.');
            if (decimal.TryParse(raw, NumberStyles.Any, CultureInfo.InvariantCulture, out var parsed))
            {
                return parsed;
            }
        }
        return null;
    }

    private static decimal? ParseGramsFromLabel(string? label)
    {
        if (string.IsNullOrWhiteSpace(label)) return null;
        var match = GramsRegex().Match(label);
        if (!match.Success) return null;
        var raw = match.Groups[1].Value.Replace(',', '.');
        return decimal.TryParse(raw, NumberStyles.Any, CultureInfo.InvariantCulture, out var d) ? d : null;
    }

    [GeneratedRegex(@"(\d+(?:[.,]\d+)?)\s*(?:g|ml)\b", RegexOptions.IgnoreCase)]
    private static partial Regex GramsRegex();
}
