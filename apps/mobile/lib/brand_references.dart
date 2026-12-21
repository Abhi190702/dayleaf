part of 'india_catalog.dart';

// Reference offers read on 21 Dec 2026 from the exact brand URLs in
// indiaIndex. Separate from current offers and actual user purchase prices.
// Blank variant or null price means the pack could not be resolved.
// Images are public links and require an explicit request.
const referenceDate = '21 Dec 2026';
const _brandSources = <String, (String, int?, String)>{
  'marula-05-moisturizer': ("", null, ""),
  'vitamin-c-ethyl-ascorbic-acid-10-acetyl-glucosamine-1': ("", null, ""),
  'vitamin-c-e-ferulic-16': ("", null, ""),
  'maleic-bond-repair-complex-3-5-shampoo': ("", null, ""),
  'nourishing-moisturizer-with-kokum-butter': (
    "50 g",
    23400,
    "https://cdn.shopify.com/s/files/1/0609/6096/4855/files/nourishing-moisturizer-with-kokum-butter-50g-01.jpg?quality=60&v=1796195422&width=750",
  ),
  'oil-balancing-moisturizer': (
    "50 ml",
    37800,
    "https://cdn.shopify.com/s/files/1/0609/6096/4855/files/OBM_13_5027a92a8a.jpg?quality=60&v=1785761950&width=750",
  ),
  'c-for-yourself-vitamin-c-serum': (
    "30 ml",
    54800,
    "https://cdn.shopify.com/s/files/1/0609/6096/4855/files/1_949a9678df.avif?quality=60&v=1796370249&width=750",
  ),
  'azicalm-redness-inflammation-relief-cream-10-azelaic-acid': (
    "",
    null,
    "https://consciouschemist.com/cdn/shop/files/6_0117ba86-cc9c-46cf-a767-41379e2b089f.webp?v=1773196476&width=1200",
  ),
  'plum-volcanic-minerals-moisture-balance-conditioner': (
    "",
    null,
    "https://plumgoodness.com/cdn/shop/files/01-Moodshot-with-text_7b216848-c01c-4e85-bc40-0f238b7dbb5b.webp?v=1793698328&width=1001",
  ),
  'coconut-milk-peptides-strength-shine-shampoo': (
    "250 ml",
    36500,
    "https://plumgoodness.com/cdn/shop/files/Listing_1st_Tile_Coconut_Shampoo_250ml_1001x1001_px_1_b39cf652-3011-43c6-a18b-9e7a284f00db.webp?v=1789643142&width=1001",
  ),
  'coconut-milk-peptides-strength-shine-conditioner-strengthens-hair-enhances-hairs-shine-100-vegan-makes-hair-soft-prevents-hair-breakage': (
    "175 g",
    30000,
    "https://plumgoodness.com/cdn/shop/files/01_43e95516-201c-4be1-9ebb-fa95da90b1bd.jpg?v=1737527834&width=1214",
  ),
  'plum-bodylovin-vanilla-caramello-body-lotion': (
    "400 ml",
    38500,
    "https://plumgoodness.com/cdn/shop/files/Trasition_Banner_VC_BL_copy.jpg_1.jpg?v=1796294325&width=1080",
  ),
  'marshmallow-melt-body-lotion-by-plum-bodylovin': (
    "",
    null,
    "https://plumgoodness.com/cdn/shop/files/MM_BodyLotion_01.jpg?v=1732173529&width=1080",
  ),
  'babassu-anti-frizz-and-smoothening-hair-conditioner': (
    "125 ml",
    26550,
    "https://www.reequil.com/cdn/shop/files/Anti-Frizz_Old_vs_New.webp?v=1770667457&width=1946",
  ),
  'dot-key-ceramides-hyaluronic-hydrating-face-cream-i-repairs-skin-barrier-intense-moisturization-sensitive-dry-skin-fragrance-free': (
    "",
    null,
    "https://www.dotandkey.com/cdn/shop/files/1-175g.jpg?v=1789649901&width=128",
  ),
  '2-vitamin-c-oil-free-moisturizer': (
    "50 g",
    26300,
    "https://discoverpilgrim.com/cdn/shop/files/1.4_e34adc27-d23a-4b34-ac81-2c4273f558bc.jpg?v=1765269704&width=1080",
  ),
  'salicylic-acid-serum': (
    "",
    null,
    "https://www.fixderma.com/cdn/shop/files/Acne_Defence_Face_Serum.webp?v=1757914277",
  ),
};

Listing _directoryListing(Listing listing) {
  final source = _brandSources[listing.handle];
  if (source == null) return listing;
  return Listing(
    listing.host,
    listing.handle,
    listing.name,
    variant: source.$1,
    paise: source.$2,
    image: photoUri(source.$3, listing.host),
  );
}
