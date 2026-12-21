"""Regenerate identity-only records from the public EU 2025 glossary.
Usage: python scripts/knowledge.py --source out/ref13 or --fetch or --check.
"""
import argparse
import hashlib
import html
import json
from pathlib import Path
import re
import urllib.request

source = "https://publications.europa.eu/resource/cellar/e1a01393-5d26-11f0-a9d0-01aa75ed71a1"
sha = "11000119ab7aec1be8e94ead69e4e37516130ea27fda3f1b5ac500f34ffe6546"
table = Path("knowledge/eu-identities.json")
generated = Path("apps/mobile/lib/ingredients.g.dart")
required = """niacinamide|retinol|retinal|glycerin|salicylic acid|glycolic acid|azelaic acid|hyaluronic acid|panthenol|urea|ascorbic acid|sodium hyaluronate|dimethicone|sodium laureth sulfate|sodium lauryl sulfate|cocamidopropyl betaine|cetearyl alcohol|tocopherol|tocopheryl acetate|aqua|allantoin|squalane|squalene|shea butter|petrolatum|lactic acid|citric acid|sodium chloride|potassium sorbate|fructose|sucrose|glucose|alcohol|alcohol denat.|benzyl alcohol|xanthan gum|zinc oxide|titanium dioxide|sodium hydroxide|butylene glycol|propylene glycol|pentylene glycol|caprylyl glycol|sorbitol|isopropyl myristate|kaolin|talc|silica|bentonite|caffeine|biotin|inositol|copper tripeptide-1|kojic acid|tranexamic acid|mandelic acid|ethylhexylglycerin|phenoxyethanol|limonene|linalool|citronellol|citral|geraniol|coumarin|eugenol|alpha-isomethyl ionone|hydroxycitronellal|camphor|menthol|benzyl benzoate|benzyl salicylate|cinnamal|benzyl cinnamate|sodium benzoate|benzoic acid|isoeugenol|methylisothiazolinone|methylchloroisothiazolinone|methylparaben|propylparaben|ethylparaben|butylparaben|bisabolol|betaine|creatine|lactose|disodium edta|tetrasodium edta|sodium citrate|stearic acid|palmitic acid|myristic acid|oleic acid|linoleic acid|linolenic acid|dicaprylyl carbonate|caprylic/capric triglyceride|polysorbate 20|polysorbate 60|polysorbate 80|cetyl alcohol|stearyl alcohol|behenyl alcohol|lanolin|cholesterol|carbomer|amodimethicone|cyclopentasiloxane|cyclohexasiloxane|cetrimonium chloride|behentrimonium chloride|behentrimonium methosulfate|piroctone olamine|zinc pyrithione|climbazole|sodium pca|pca|octocrylene|ethylhexyl methoxycinnamate|ethylhexyl triazone|butyl methoxydibenzoylmethane|homosalate|zinc pca|arginine|leucine|isoleucine|serine|lysine|tryptophan|cysteine|glycine|proline|valine|tyrosine|alanine|methionine|histidine|taurine|chitosan|gelatin|sulfur|arbutin|alpha-arbutin|trehalose|sodium lactate|dimethiconol|triethanolamine|tromethamine|hydrogenated lecithin|lecithin|gluconolactone|beta-glucan|ectoin|hexylene glycol|ethyl ascorbic acid|sodium ascorbyl phosphate|magnesium ascorbyl phosphate|tetrahexyldecyl ascorbate|ascorbyl glucoside|3-o-ethyl ascorbic acid|aloe barbadensis leaf juice|camellia sinensis leaf extract|centella asiatica extract|madecassoside|asiaticoside|avena sativa kernel flour|hydroxyethylcellulose|coco-betaine|sodium cocoyl isethionate|sodium methyl cocoyl taurate|sodium lauroyl sarcosinate|sodium cocoyl glutamate|disodium laureth sulfosuccinate|ammonium lauryl sulfate|ammonium laureth sulfate|sodium c14-16 olefin sulfonate|disodium cocoamphodiacetate|decyl glucoside|coco-glucoside|lauryl glucoside|caprylyl/capryl glucoside|polysilicone-15|guar hydroxypropyltrimonium chloride|hydrolyzed silk|hydrolyzed keratin|hydrolyzed wheat protein|hydrolyzed collagen|collagen|keratin|silk|honey|cera alba|paraffinum liquidum|paraffin|ethylhexyl palmitate|peg-40 hydrogenated castor oil|peg-100 stearate|glyceryl stearate|sodium phytate|sodium gluconate|cetyl palmitate|hydrogen peroxide|sodium bicarbonate|glycereth-26|hydroxyacetophenone|caprylhydroxamic acid|maltodextrin|inulin|maltose|cellulose|sodium sulfite|propanediol|1,2-hexanediol|polyisobutene|hydrogenated polyisobutene|castor oil|butyrospermum parkii butter|theobroma cacao seed butter|mangifera indica seed butter|zea mays starch|oryza sativa starch|rice bran oil|cocos nucifera oil|simmondsia chinensis seed oil|ricinus communis seed oil|argania spinosa kernel oil|melaleuca alternifolia leaf oil|olea europaea fruit oil|helianthus annuus seed oil|prunus amygdalus dulcis oil|vitis vinifera seed oil|rosa canina fruit oil|hydrogenated castor oil|persea gratissima oil|glycine soja oil|macadamia integrifolia seed oil|prunus armeniaca kernel oil|oryza sativa bran oil|sesamum indicum seed oil|linum usitatissimum seed oil""".split("|")
def select(raw):
    if hashlib.sha256(raw).hexdigest() != sha:
        raise ValueError("Review upstream changes before regenerating")
    pairs = re.findall(r'<p class="oj-tbl-txt">(\d+)</p>\s*</td>\s*<td[^>]+>\s*<p class="oj-tbl-txt">([^<>]+)</p>', raw.decode())
    names = {html.unescape(n).strip().lower():int(k) for k,n in pairs}
    if len(names)<24000 or names["niacinamide"]!=17380:
        raise ValueError("Unexpected glossary format")
    picked = set(required).intersection(names)
    print("Unlisted spellings excluded", sorted(set(required)-picked))
    # Related ingredient families remain separate from individual names.
    for pattern, count in [(r"ceramide [a-z]+",35),(r"(?:ascorbyl|retinyl|tocopheryl) [a-z]+",50),
                           (r"(?:glyceryl|sorbitan|polyglyceryl-10) [a-z]+",55),
                           (r"(?:cocamidopropyl|cocoyl|lauryl|laureth|sodium lauroyl|sodium cocoyl) [a-z ]+",60),
                           (r"(?:[a-z]+ )?dimethicone(?: [a-z]+)?",28),
                           (r"hydrolyzed [a-z]+ protein",36),(r"[a-z]+ [a-z]+ (?:leaf|kernel|seed|fruit) oil",72),
                           (r"(?:sodium|potassium|magnesium|zinc|calcium) [a-z]+",80)]:
        eligible=[n for n in names if re.fullmatch(pattern,n) and n not in picked]
        picked.update(sorted(eligible,key=lambda n:(len(n),n))[:count])
    return {n:names[n] for n in sorted(picked)}

def render(data):
    assert len(data)>=200 and len(set(data.values()))==len(data)
    assert all(i>0 and n==n.strip().lower() and re.fullmatch(r"[a-z0-9, ./-]{2,70}", n) for n,i in data.items())
    assert set(required[:19])<=set(data)
    return ("// Generated by scripts/knowledge.py. EU 2025/1175, Annex, common names only.\n"
            "// © European Union 2025, adapted selection. See knowledge/SOURCES.md.\n"
            "const ingredientIds = <String, int>{\n"+
            "".join(f"  '{n}': {i},\n" for n,i in data.items())+"};\n")

if __name__ == "__main__":
    p=argparse.ArgumentParser()
    group=p.add_mutually_exclusive_group(required=True)
    group.add_argument("--source",type=Path)
    group.add_argument("--fetch",action="store_true")
    group.add_argument("--check",action="store_true")
    args=p.parse_args()
    if args.check:
        records=json.loads(table.read_text())
        if generated.read_text(encoding="utf-8")!=render(records):
            raise ValueError("Generated glossary differs")
    else:
        raw = args.source.read_bytes() if args.source else urllib.request.urlopen(urllib.request.Request(source,headers={"Accept":"application/xhtml+xml","Accept-Language":"en"}),timeout=90).read()
        records=select(raw)
        code=render(records)
        table.parent.mkdir(exist_ok=True)
        table.write_text(json.dumps(records,indent=2)+"\n",encoding="utf-8")
        generated.write_text(code,encoding="utf-8")
    print(len(records),"distinct official label identities")
