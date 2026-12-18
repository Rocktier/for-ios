#!/usr/bin/env python3
"""Merge 《说文解字》 entries + oracle-form intent lines into glyphs.json.

Source data: shuowen.org database (Apache-2.0) as packaged by
github.com/Ivan666jjj/yigezi (MIT). 只取原文 / 部首 / 反切；
该项目另带的上古音、中古音拟音来源站未明示授权，故不入库。

Usage: python3 scripts/build_shuowen.py /path/to/shuowen.json
"""
import json
import re
import sys
from pathlib import Path

GLYPHS = Path(__file__).resolve().parent.parent / \
    "Packages/BoneAndInkData/Sources/BoneAndInkData/Resources/glyphs.json"

# 说文 headword is the 正体; our catalog stores the modern simplified form.
ALT = {"明": "朙", "春": "萅", "年": "秊", "智": "知", "晨": "䢅", "雪": "䨮", "星": "曟"}

# 原文未标「象形／指事／会意／形声」时，按说解人工判定。
LIUSHU = {
    "林": "会意", "川": "象形", "立": "指事", "休": "会意", "眾": "会意", "走": "会意",
    "絲": "会意", "好": "会意", "安": "会意", "友": "会意", "光": "会意", "旦": "指事",
    "昔": "会意", "夕": "指事", "吉": "会意", "危": "会意", "寒": "会意",
    "玉": "象形", "化": "会意", "雲": "形声", "見": "会意",
    # 「五聲八音緫名」「亾聲」里的「聲」不是说解结构，人工判回象形。
    "樂": "象形", "長": "象形",
}

# 甲骨字形的白话意象注解（英文，面向海外用户）。
INTENT = {
    "ri": "a ring with a dot inside — the sun, drawn whole",
    "yue": "a crescent with a seed of light — the moon at half",
    "shan": "three peaks in a row, the middle one tallest",
    "shui": "a bending current with ripples on either side",
    "huo": "upward flames with sparks at the base",
    "mu": "a tree: branches reaching up, roots reaching down",
    "lin": "two trees standing side by side",
    "sen": "three trees packed together — a closed canopy",
    "yu": "an arch of sky with drops falling inside it",
    "yun": "curling vapor above falling water",
    "feng": "a winged spirit sweeping across — wind read as a phoenix",
    "xing": "scattered points around a bright one — stars in a night sky",
    "chuan": "water running between two banks",
    "shi": "a fragment sheltered under a cliff shelf",
    "tu": "a clod rising out of the ground line",
    "ren": "a person in profile, arms folded behind",
    "da": "a person standing front-on, arms flung wide",
    "li": "a person planted on the line of the earth",
    "xiu": "a person leaning against a tree, resting",
    "cong": "one person walking behind another",
    "zhong": "three people gathered beneath a sun",
    "jian": "a crouching figure with a large, open eye",
    "yan": "a mouth with a mark rising out of it — words",
    "xin": "the heart sac, drawn with its chambers",
    "mu-2": "an eye: lid above, pupil inside",
    "er": "an outer ear with its inner curl",
    "kou": "an open mouth",
    "zou": "a runner swinging arms, a foot in mid-stride",
    "wu": "a dancer with arms spread and feathers in the hair",
    "men": "two door leaves set side by side — a gate",
    "jia": "a roof sheltering a pig — a settled home",
    "shi-2": "someone arriving inside a roofed space",
    "zhou": "a boat seen from above, ribs across the hull",
    "che": "two wheels, an axle, and the carriage between them",
    "dao": "a blade with its back curved",
    "gong": "a strung bow, both limbs bent",
    "min": "a shallow bowl standing on its foot",
    "yu-2": "three jade pieces threaded on one cord",
    "si": "two hanks of silk wound side by side",
    "wang-2": "cords knotted into a mesh — a net",
    "yi": "a robe: crossed collar, sleeves hanging",
    "ming": "a moon and a window pane together — light",
    "hao": "a woman holding a child",
    "an": "a woman at ease beneath a roof",
    "he": "a mouth beside a grain stalk — tuned, answering",
    "you": "two hands reaching toward each other",
    "le": "strings stretched over wood with a drum below",
    "meng": "a sleeping figure whose eyes are still moving",
    "guang": "a flame carried above a person's head",
    "chun": "grass and sun together — spring pushing growth",
    "qiu": "grain ripening in the firelight of harvest",
    "dan": "the sun sitting just above the horizon",
    "xi": "meat laid out and dried in the sun — the days before",
    "jin": "a lid closing over a mouth — this moment",
    "nian": "ripened grain carried on a back — one turn of harvest",
    "sui": "a foot and an axe — the year cutting its round",
    "zhao": "the sun rising between grasses over the water — morning",
    "xi-2": "the moon only half seen — dusk",
    "sheng": "a sprout breaking up through the soil",
    "chang": "an elder with long hair streaming down",
    "xing-2": "a crossroads where four paths meet",
    "ding": "a three-legged cauldron with two handles",
    "gu": "a drum on its stand, a hand raising the stick",
    "hu": "a bellied vessel with a neck and a lid",
    "zhi": "an arrow flying out of a mouth — knowing",
    "xi-3": "a drum and an open mouth — joy at music",
    "ji": "an upright mouth speaking well — auspicious",
    "mei": "a figure wearing ram horns — fine, beautiful",
    "wei": "a figure crouched at the edge of a height",
    "si-2": "a person kneeling beside bones — the parting",
    "you-2": "a thin thread and a small effort — young",
    "xian": "a foot stepping out ahead of everyone",
    "hua": "one figure upright, the other flipped — transformation",
    "bao": "an adult carrying a child on the back",
    "zong": "an ancestor tablet beneath a roof — the lineage hall",
    "zhu": "a figure kneeling, mouth at the spirit tablet",
    "han": "a person under a roof, grass below, ice beneath that",
    "chen": "hands working the field while the star is still up — dawn",
    "ye": "a shelter at dusk with a figure arriving home",
    "xue": "rain shaken down like fluff from a broom — snow",
}

BOILERPLATE = re.compile(r"凡[^。]*之屬皆从[^。]*。")


def classify(text: str, headword: str):
    if headword in LIUSHU:
        return LIUSHU[headword]
    if "象形" in text:
        return "象形"
    if "指事" in text:
        return "指事"
    if "会意" in text or "會意" in text:
        return "会意"
    if "聲" in text or "声" in text:
        return "形声"
    if re.search(r"从[^。]{1,6}从", text):
        return "会意"
    if "象" in text:
        return "象形"
    return None


def main():
    if len(sys.argv) != 2:
        print(__doc__)
        return 1
    sw = json.load(open(sys.argv[1], encoding="utf-8"))
    doc = json.loads(GLYPHS.read_text(encoding="utf-8"))
    glyphs = doc if isinstance(doc, list) else doc["glyphs"]
    filled, skipped = 0, []
    for g in glyphs:
        g["intent"] = INTENT[g["id"]]
        if g["id"] == "wang-2":
            # Oracular has 网 but not 網; the oracle tile must render the covered form.
            g["oracleChar"] = "网"
        head = None
        for cand in (g.get("traditional"), ALT.get(g.get("traditional", "")), g["hanzi"], ALT.get(g["hanzi"], "")):
            if cand and cand in sw:
                head = cand
                break
        if not head:
            g["shuowen"] = None
            skipped.append(g["id"])
            continue
        entry = sw[head]
        text = BOILERPLATE.sub("", (entry.get("e") or "")).strip()
        g["shuowen"] = {
            "headword": head,
            "text": text,
            "radical": entry.get("r"),
            "fanqie": entry.get("f"),
            "liushu": classify(text, head),
        }
        filled += 1
    missing_liushu = [g["id"] for g in glyphs if (g.get("shuowen") or {}).get("liushu") is None]
    GLYPHS.write_text(json.dumps(doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"shuowen filled {filled}/{len(glyphs)}; skipped {skipped}; missing liushu {missing_liushu}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
