import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import '../theme/tokens.dart';

/// Flag emoji draw as flags here: not on Windows, whose fonts show two boxed
/// letters instead. There the country goes by its ISO code in a [CountryTag].
/// Tests set it to check both looks.
bool showFlagEmoji = !Platform.isWindows;

/// The country of a group: its flag, or on Windows its code in a small tag.
/// Nothing for a group that is not a country's.
class CountryTag extends StatelessWidget {
  const CountryTag(this.code, {super.key});
  final String code;

  @override
  Widget build(BuildContext context) {
    final flag = countryFlag(code);
    if (flag.isEmpty) return const SizedBox.shrink();
    if (showFlagEmoji) return Text(flag, style: const TextStyle(fontSize: 16, height: 1.1));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: Pa.raised,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: Pa.lineStrong),
      ),
      child: Text(
        code.toUpperCase(),
        textDirection: TextDirection.ltr,
        style: TextStyle(color: Pa.text2, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.4),
      ),
    );
  }
}

/// The label a group goes by in the app's language: the core names a group
/// it made by country in English ("Poland", contract.CountryName); that name
/// is shown in the person's language. A name the person gave stays as it is.
String groupLabel(RouteGroup g, String localeName) {
  final code = g.country.toUpperCase();
  final entry = _countries[code];
  if (entry == null || g.label != _coreName(entry.$1)) return g.label;
  final lang = localeName.split(RegExp('[_-]')).first;
  final i = _languages.indexOf(lang);
  return i < 0 ? g.label : entry.$2[i];
}

/// The English name the core gives a country: the words of its first name,
/// each capitalised, the ones of three letters or fewer in capitals ("UAE";
/// it also gives "NEW Zealand").
String _coreName(String english) => [
  for (final w in english.split(' ')) w.length <= 3 ? w.toUpperCase() : '${w[0].toUpperCase()}${w.substring(1)}',
].join(' ');

const _languages = ['en', 'ru', 'de', 'fr', 'es', 'pt', 'zh', 'ja', 'ko', 'hi', 'ar'];

/// The countries the core reads from route labels (core/contract/country.go):
/// its first English name, then the name in each of [_languages].
const _countries = <String, (String, List<String>)>{
  'AE': (
    'uae',
    [
      'UAE', 'ОАЭ', 'VAE', 'Émirats arabes unis', 'Emiratos Árabes Unidos', 'Emirados Árabes Unidos', '阿联酋', 'アラブ首長国連邦',
      '아랍에미리트', 'संयुक्त अरब अमीरात', 'الإمارات',
    ],
  ),
  'AM': (
    'armenia',
    [
      'Armenia', 'Армения', 'Armenien', 'Arménie', 'Armenia', 'Armênia', '亚美尼亚', 'アルメニア', '아르메니아', 'आर्मेनिया',
      'أرمينيا',
    ],
  ),
  'AR': (
    'argentina',
    [
      'Argentina', 'Аргентина', 'Argentinien', 'Argentine', 'Argentina', 'Argentina', '阿根廷', 'アルゼンチン', '아르헨티나',
      'अर्जेंटीना', 'الأرجنتين',
    ],
  ),
  'AT': (
    'austria',
    [
      'Austria', 'Австрия', 'Österreich', 'Autriche', 'Austria', 'Áustria', '奥地利', 'オーストリア', '오스트리아', 'ऑस्ट्रिया',
      'النمسا',
    ],
  ),
  'AU': (
    'australia',
    [
      'Australia', 'Австралия', 'Australien', 'Australie', 'Australia', 'Austrália', '澳大利亚', 'オーストラリア', '오스트레일리아',
      'ऑस्ट्रेलिया', 'أستراليا',
    ],
  ),
  'BE': (
    'belgium',
    [
      'Belgium', 'Бельгия', 'Belgien', 'Belgique', 'Bélgica', 'Bélgica', '比利时', 'ベルギー', '벨기에', 'बेल्जियम', 'بلجيكا',
    ],
  ),
  'BG': (
    'bulgaria',
    [
      'Bulgaria', 'Болгария', 'Bulgarien', 'Bulgarie', 'Bulgaria', 'Bulgária', '保加利亚', 'ブルガリア', '불가리아', 'बुल्गारिया',
      'بلغاريا',
    ],
  ),
  'BR': (
    'brazil',
    [
      'Brazil', 'Бразилия', 'Brasilien', 'Brésil', 'Brasil', 'Brasil', '巴西', 'ブラジル', '브라질', 'ब्राज़ील', 'البرازيل',
    ],
  ),
  'BY': (
    'belarus',
    [
      'Belarus', 'Беларусь', 'Belarus', 'Biélorussie', 'Bielorrusia', 'Bielorrússia', '白俄罗斯', 'ベラルーシ', '벨라루스',
      'बेलारूस', 'بيلاروس',
    ],
  ),
  'CA': ('canada', ['Canada', 'Канада', 'Kanada', 'Canada', 'Canadá', 'Canadá', '加拿大', 'カナダ', '캐나다', 'कनाडा', 'كندا']),
  'CH': (
    'switzerland',
    [
      'Switzerland', 'Швейцария', 'Schweiz', 'Suisse', 'Suiza', 'Suíça', '瑞士', 'スイス', '스위스', 'स्विट्ज़रलैंड', 'سويسرا',
    ],
  ),
  'CL': ('chile', ['Chile', 'Чили', 'Chile', 'Chili', 'Chile', 'Chile', '智利', 'チリ', '칠레', 'चिली', 'تشيلي']),
  'CN': ('china', ['China', 'Китай', 'China', 'Chine', 'China', 'China', '中国', '中国', '중국', 'चीन', 'الصين']),
  'CY': (
    'cyprus',
    [
      'Cyprus', 'Кипр', 'Zypern', 'Chypre', 'Chipre', 'Chipre', '塞浦路斯', 'キプロス', '키프로스', 'साइप्रस', 'قبرص',
    ],
  ),
  'CZ': (
    'czechia',
    [
      'Czechia', 'Чехия', 'Tschechien', 'Tchéquie', 'Chequia', 'Tchéquia', '捷克', 'チェコ', '체코', 'चेकिया', 'التشيك',
    ],
  ),
  'DE': (
    'germany',
    [
      'Germany', 'Германия', 'Deutschland', 'Allemagne', 'Alemania', 'Alemanha', '德国', 'ドイツ', '독일', 'जर्मनी', 'ألمانيا',
    ],
  ),
  'DK': (
    'denmark',
    [
      'Denmark', 'Дания', 'Dänemark', 'Danemark', 'Dinamarca', 'Dinamarca', '丹麦', 'デンマーク', '덴마크', 'डेनमार्क',
      'الدنمارك',
    ],
  ),
  'EE': (
    'estonia',
    [
      'Estonia', 'Эстония', 'Estland', 'Estonie', 'Estonia', 'Estônia', '爱沙尼亚', 'エストニア', '에스토니아', 'एस्टोनिया',
      'إستونيا',
    ],
  ),
  'ES': (
    'spain',
    [
      'Spain', 'Испания', 'Spanien', 'Espagne', 'España', 'Espanha', '西班牙', 'スペイン', '스페인', 'स्पेन', 'إسبانيا',
    ],
  ),
  'FI': (
    'finland',
    [
      'Finland', 'Финляндия', 'Finnland', 'Finlande', 'Finlandia', 'Finlândia', '芬兰', 'フィンランド', '핀란드', 'फ़िनलैंड',
      'فنلندا',
    ],
  ),
  'FR': (
    'france',
    [
      'France', 'Франция', 'Frankreich', 'France', 'Francia', 'França', '法国', 'フランス', '프랑스', 'फ़्रांस', 'فرنسا',
    ],
  ),
  'GB': (
    'united kingdom',
    [
      'United Kingdom', 'Великобритания', 'Vereinigtes Königreich', 'Royaume-Uni', 'Reino Unido', 'Reino Unido', '英国',
      'イギリス', '영국', 'यूनाइटेड किंगडम', 'المملكة المتحدة',
    ],
  ),
  'GE': (
    'georgia',
    [
      'Georgia', 'Грузия', 'Georgien', 'Géorgie', 'Georgia', 'Geórgia', '格鲁吉亚', 'ジョージア', '조지아', 'जॉर्जिया', 'جورجيا',
    ],
  ),
  'GR': (
    'greece',
    [
      'Greece', 'Греция', 'Griechenland', 'Grèce', 'Grecia', 'Grécia', '希腊', 'ギリシャ', '그리스', 'यूनान', 'اليونان',
    ],
  ),
  'HK': (
    'hong kong',
    [
      'Hong Kong', 'Гонконг', 'Hongkong', 'Hong Kong', 'Hong Kong', 'Hong Kong', '香港', '香港', '홍콩', 'हांगकांग',
      'هونغ كونغ',
    ],
  ),
  'HR': (
    'croatia',
    [
      'Croatia', 'Хорватия', 'Kroatien', 'Croatie', 'Croacia', 'Croácia', '克罗地亚', 'クロアチア', '크로아티아', 'क्रोएशिया',
      'كرواتيا',
    ],
  ),
  'HU': (
    'hungary',
    [
      'Hungary', 'Венгрия', 'Ungarn', 'Hongrie', 'Hungría', 'Hungria', '匈牙利', 'ハンガリー', '헝가리', 'हंगरी', 'المجر',
    ],
  ),
  'ID': (
    'indonesia',
    [
      'Indonesia', 'Индонезия', 'Indonesien', 'Indonésie', 'Indonesia', 'Indonésia', '印度尼西亚', 'インドネシア', '인도네시아',
      'इंडोनेशिया', 'إندونيسيا',
    ],
  ),
  'IE': (
    'ireland',
    [
      'Ireland', 'Ирландия', 'Irland', 'Irlande', 'Irlanda', 'Irlanda', '爱尔兰', 'アイルランド', '아일랜드', 'आयरलैंड', 'أيرلندا',
    ],
  ),
  'IL': (
    'israel',
    [
      'Israel', 'Израиль', 'Israel', 'Israël', 'Israel', 'Israel', '以色列', 'イスラエル', '이스라엘', 'इज़राइल', 'إسرائيل',
    ],
  ),
  'IN': ('india', ['India', 'Индия', 'Indien', 'Inde', 'India', 'Índia', '印度', 'インド', '인도', 'भारत', 'الهند']),
  'IS': (
    'iceland',
    [
      'Iceland', 'Исландия', 'Island', 'Islande', 'Islandia', 'Islândia', '冰岛', 'アイスランド', '아이슬란드', 'आइसलैंड', 'آيسلندا',
    ],
  ),
  'IT': (
    'italy',
    [
      'Italy', 'Италия', 'Italien', 'Italie', 'Italia', 'Itália', '意大利', 'イタリア', '이탈리아', 'इटली', 'إيطاليا',
    ],
  ),
  'JP': ('japan', ['Japan', 'Япония', 'Japan', 'Japon', 'Japón', 'Japão', '日本', '日本', '일본', 'जापान', 'اليابان']),
  'KR': (
    'korea',
    [
      'South Korea', 'Южная Корея', 'Südkorea', 'Corée du Sud', 'Corea del Sur', 'Coreia do Sul', '韩国', '韓国', '대한민국',
      'दक्षिण कोरिया', 'كوريا الجنوبية',
    ],
  ),
  'KZ': (
    'kazakhstan',
    [
      'Kazakhstan', 'Казахстан', 'Kasachstan', 'Kazakhstan', 'Kazajistán', 'Cazaquistão', '哈萨克斯坦', 'カザフスタン', '카자흐스탄',
      'कज़ाखस्तान', 'كازاخستان',
    ],
  ),
  'LT': (
    'lithuania',
    [
      'Lithuania', 'Литва', 'Litauen', 'Lituanie', 'Lituania', 'Lituânia', '立陶宛', 'リトアニア', '리투아니아', 'लिथुआनिया',
      'ليتوانيا',
    ],
  ),
  'LU': (
    'luxembourg',
    [
      'Luxembourg', 'Люксембург', 'Luxemburg', 'Luxembourg', 'Luxemburgo', 'Luxemburgo', '卢森堡', 'ルクセンブルク', '룩셈부르크',
      'लक्ज़मबर्ग', 'لوكسمبورغ',
    ],
  ),
  'LV': (
    'latvia',
    [
      'Latvia', 'Латвия', 'Lettland', 'Lettonie', 'Letonia', 'Letônia', '拉脱维亚', 'ラトビア', '라트비아', 'लातविया', 'لاتفيا',
    ],
  ),
  'MD': (
    'moldova',
    [
      'Moldova', 'Молдова', 'Moldau', 'Moldavie', 'Moldavia', 'Moldávia', '摩尔多瓦', 'モルドバ', '몰도바', 'मॉल्डोवा', 'مولدوفا',
    ],
  ),
  'MX': (
    'mexico',
    [
      'Mexico', 'Мексика', 'Mexiko', 'Mexique', 'México', 'México', '墨西哥', 'メキシコ', '멕시코', 'मैक्सिको', 'المكسيك',
    ],
  ),
  'MY': (
    'malaysia',
    [
      'Malaysia', 'Малайзия', 'Malaysia', 'Malaisie', 'Malasia', 'Malásia', '马来西亚', 'マレーシア', '말레이시아', 'मलेशिया',
      'ماليزيا',
    ],
  ),
  'NL': (
    'netherlands',
    [
      'Netherlands', 'Нидерланды', 'Niederlande', 'Pays-Bas', 'Países Bajos', 'Países Baixos', '荷兰', 'オランダ', '네덜란드',
      'नीदरलैंड', 'هولندا',
    ],
  ),
  'NO': (
    'norway',
    [
      'Norway', 'Норвегия', 'Norwegen', 'Norvège', 'Noruega', 'Noruega', '挪威', 'ノルウェー', '노르웨이', 'नॉर्वे', 'النرويج',
    ],
  ),
  'NZ': (
    'new zealand',
    [
      'New Zealand', 'Новая Зеландия', 'Neuseeland', 'Nouvelle-Zélande', 'Nueva Zelanda', 'Nova Zelândia', '新西兰',
      'ニュージーランド', '뉴질랜드', 'न्यूज़ीलैंड', 'نيوزيلندا',
    ],
  ),
  'PL': (
    'poland',
    [
      'Poland', 'Польша', 'Polen', 'Pologne', 'Polonia', 'Polônia', '波兰', 'ポーランド', '폴란드', 'पोलैंड', 'بولندا',
    ],
  ),
  'PT': (
    'portugal',
    [
      'Portugal', 'Португалия', 'Portugal', 'Portugal', 'Portugal', 'Portugal', '葡萄牙', 'ポルトガル', '포르투갈', 'पुर्तगाल',
      'البرتغال',
    ],
  ),
  'RO': (
    'romania',
    [
      'Romania', 'Румыния', 'Rumänien', 'Roumanie', 'Rumania', 'Romênia', '罗马尼亚', 'ルーマニア', '루마니아', 'रोमानिया',
      'رومانيا',
    ],
  ),
  'RS': (
    'serbia',
    [
      'Serbia', 'Сербия', 'Serbien', 'Serbie', 'Serbia', 'Sérvia', '塞尔维亚', 'セルビア', '세르비아', 'सर्बिया', 'صربيا',
    ],
  ),
  'RU': ('russia', ['Russia', 'Россия', 'Russland', 'Russie', 'Rusia', 'Rússia', '俄罗斯', 'ロシア', '러시아', 'रूस', 'روسيا']),
  'SE': (
    'sweden',
    [
      'Sweden', 'Швеция', 'Schweden', 'Suède', 'Suecia', 'Suécia', '瑞典', 'スウェーデン', '스웨덴', 'स्वीडन', 'السويد',
    ],
  ),
  'SG': (
    'singapore',
    [
      'Singapore', 'Сингапур', 'Singapur', 'Singapour', 'Singapur', 'Singapura', '新加坡', 'シンガポール', '싱가포르', 'सिंगापुर',
      'سنغافورة',
    ],
  ),
  'SI': (
    'slovenia',
    [
      'Slovenia', 'Словения', 'Slowenien', 'Slovénie', 'Eslovenia', 'Eslovênia', '斯洛文尼亚', 'スロベニア', '슬로베니아',
      'स्लोवेनिया', 'سلوفينيا',
    ],
  ),
  'SK': (
    'slovakia',
    [
      'Slovakia', 'Словакия', 'Slowakei', 'Slovaquie', 'Eslovaquia', 'Eslováquia', '斯洛伐克', 'スロバキア', '슬로바키아',
      'स्लोवाकिया', 'سلوفاكيا',
    ],
  ),
  'TH': (
    'thailand',
    [
      'Thailand', 'Таиланд', 'Thailand', 'Thaïlande', 'Tailandia', 'Tailândia', '泰国', 'タイ', '태국', 'थाईलैंड', 'تايلاند',
    ],
  ),
  'TR': (
    'turkey',
    [
      'Türkiye', 'Турция', 'Türkei', 'Turquie', 'Turquía', 'Turquia', '土耳其', 'トルコ', '튀르키예', 'तुर्किये', 'تركيا',
    ],
  ),
  'TW': ('taiwan', ['Taiwan', 'Тайвань', 'Taiwan', 'Taïwan', 'Taiwán', 'Taiwan', '台湾', '台湾', '대만', 'ताइवान', 'تايوان']),
  'UA': (
    'ukraine',
    [
      'Ukraine', 'Украина', 'Ukraine', 'Ukraine', 'Ucrania', 'Ucrânia', '乌克兰', 'ウクライナ', '우크라이나', 'यूक्रेन', 'أوكرانيا',
    ],
  ),
  'US': (
    'united states',
    [
      'United States', 'США', 'USA', 'États-Unis', 'Estados Unidos', 'Estados Unidos', '美国', 'アメリカ', '미국', 'अमेरिका',
      'الولايات المتحدة',
    ],
  ),
  'UZ': (
    'uzbekistan',
    [
      'Uzbekistan', 'Узбекистан', 'Usbekistan', 'Ouzbékistan', 'Uzbekistán', 'Uzbequistão', '乌兹别克斯坦', 'ウズベキスタン',
      '우즈베키스탄', 'उज़्बेकिस्तान', 'أوزبكستان',
    ],
  ),
  'VN': (
    'vietnam',
    [
      'Vietnam', 'Вьетнам', 'Vietnam', 'Vietnam', 'Vietnam', 'Vietnã', '越南', 'ベトナム', '베트남', 'वियतनाम', 'فيتنام',
    ],
  ),
  'ZA': (
    'south africa',
    [
      'South Africa', 'ЮАР', 'Südafrika', 'Afrique du Sud', 'Sudáfrica', 'África do Sul', '南非', '南アフリカ', '남아프리카 공화국',
      'दक्षिण अफ़्रीका', 'جنوب أفريقيا',
    ],
  ),
};
