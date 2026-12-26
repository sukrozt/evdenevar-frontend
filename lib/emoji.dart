import 'models/item.dart';
import 'models/item_category.dart';
import 'text.dart';

/// Picks an emoji from the item's name, or else from its category.
String itemEmoji(Item item) => emojiForItemName(item.name, item.category);

String emojiForItemName(String name, ItemCategory? category) =>
    _find(name, _items) ?? (category ?? ItemCategory.other).emoji;

String roomEmoji(String name) => _find(name, _rooms) ?? '🚪';

String locationEmoji(String name) => _find(name, _locations) ?? '📍';

/// The longest matching keyword wins: "çay bardağı" is a glass, not tea.
String? _find(String name, Map<String, String> emojiByKeywords) {
  final words = foldText(name).split(RegExp(r'[^a-z0-9]+')).where((w) => w.isNotEmpty);
  // Leading space, so that keywords only match from the start of a word.
  final text = ' ${words.join(' ')} ';
  String? best;
  var bestLength = 0;
  emojiByKeywords.forEach((keywords, emoji) {
    for (final keyword in keywords.split(',')) {
      // Longer keywords may carry a suffix (yumurta-lar). Short ones must be the
      // whole word, otherwise "et" would match "etiket".
      final pattern = keyword.length <= 3 ? ' $keyword ' : ' $keyword';
      if (keyword.length > bestLength && text.contains(pattern)) {
        best = emoji;
        bestLength = keyword.length;
      }
    }
  });
  return best;
}

// Keywords are written the way foldText leaves them: lower case, no accents.
// Endings that change with a suffix are left out (bardak/bardagi: "barda").
const _items = {
  // Food and drink
  'sut,milk,ayran,kefir': '🥛',
  'yogurt,yoghurt': '🥣',
  'yumurta,egg,eggs': '🥚',
  'peynir,kasar,cheese': '🧀',
  'tereyag,margarin,butter': '🧈',
  'ekmek,ekmeg,bread': '🍞',
  'simit,bagel': '🥯',
  'makarna,spagetti,eriste,pasta,noodle': '🍝',
  'pirinc,pilav,bulgur,rice': '🍚',
  'un,flour,yulaf,oats': '🌾',
  'mercimek,mercimeg,nohut,fasulye,barbunya,bean': '🫘',
  'et,kiyma,biftek,kofte,meat,beef,steak': '🥩',
  'sucuk,sucug,salam,sosis,pastirma,bacon,sausage': '🥓',
  'tavuk,tavug,pilic,chicken': '🍗',
  'balik,balig,somon,ton baligi,hamsi,fish,tuna,salmon': '🐟',
  'domates,salca,ketcap,tomato,ketchup': '🍅',
  'salatalik,salatalig,hiyar,tursu,cucumber,pickle': '🥒',
  'patates,potato': '🥔',
  'sogan,onion': '🧅',
  'sarimsak,sarimsag,garlic': '🧄',
  'havuc,carrot': '🥕',
  'biber,pepper': '🌶️',
  'patlican,eggplant': '🍆',
  'misir,corn': '🌽',
  'brokoli,karnabahar,broccoli': '🥦',
  'marul,ispanak,ispanag,maydanoz,roka,nane,dereotu,lettuce,spinach': '🥬',
  'mantar,mushroom': '🍄',
  'zeytin,olive,olives': '🫒',
  'zeytinyag,sivi yag,aycicek yag,olive oil': '🫒',
  'elma,apple': '🍎',
  'armut,pear': '🍐',
  'muz,banana': '🍌',
  'portakal,mandalina,orange': '🍊',
  'limon,lemon': '🍋',
  'cilek,strawberry': '🍓',
  'uzum,grape': '🍇',
  'karpuz,watermelon': '🍉',
  'kavun,melon': '🍈',
  'seftali,kayisi,peach': '🍑',
  'kiraz,visne,cherry': '🍒',
  'ananas,pineapple': '🍍',
  'kivi,kiwi': '🥝',
  'avokado,avocado': '🥑',
  'findik,findig,fistik,fistig,ceviz,badem,kuruyemis,peanut,walnut,nuts': '🥜',
  'tuz,salt,baharat,karabiber,kekik,kekig,kimyon,spice': '🧂',
  'seker,sugar,candy': '🍬',
  'bal,honey,recel,marmelat,pekmez,jam': '🍯',
  'cikolata,nutella,kakao,chocolate': '🍫',
  'biskuvi,kurabiye,kraker,cookie,biscuit': '🍪',
  'kek,pasta malzeme,cake': '🍰',
  'dondurma,ice cream': '🍦',
  'cips,chips,patates cips': '🍟',
  'pizza': '🍕',
  'corba,soup,konserve,canned': '🥫',
  'su,water,maden suyu,soda': '💧',
  'cay,tea,bitki cay': '🍵',
  'kahve,coffee,nescafe': '☕',
  'kola,cola,gazoz,meyve suyu,juice': '🧃',
  'bira,beer': '🍺',
  'sarap,wine': '🍷',
  // Cleaning and care
  'deterjan,detergent,yumusatici,camasir suyu,bleach,temizleyici': '🧴',
  'sampuan,shampoo,krem,cream,losyon,dus jeli,sac kremi': '🧴',
  'sabun,soap': '🧼',
  'sunger,sponge': '🧽',
  'tuvalet kagi,kagit havlu,pecete,mendil,toilet paper,tissue': '🧻',
  'dis macun,dis firca,toothpaste,toothbrush': '🪥',
  'supurge,broom,vileda,paspas,mop': '🧹',
  'cop poset,cop torba,cop kova,trash': '🗑️',
  'tiras,jilet,razor': '🪒',
  'parfum,deodorant,perfume': '🌸',
  'ruj,makyaj,lipstick,makeup': '💄',
  'havlu,towel': '🛁',
  'bebek bezi,diaper,mama,biberon': '🍼',
  // Medicine
  'ilac,hap,tablet ilac,vitamin,agri kesici,parol,aspirin,pill': '💊',
  'yara bandi,yara bant,bandaj,gazli bez,bandage': '🩹',
  'termometre,ates olcer,thermometer': '🌡️',
  'surup,syrup': '🧪',
  'maske,mask': '😷',
  // Office
  'kalem,pen,pencil': '✏️',
  'boya,paint': '🎨',
  'defter,notebook,ajanda': '📓',
  'kitap,kitab,book': '📚',
  'kagit,kagid,paper,etiket': '📄',
  'dosya,klasor,folder': '📁',
  'makas,scissors': '✂️',
  'cetvel,ruler': '📏',
  'atas,paperclip': '📎',
  'zimba,raptiye,stapler': '📌',
  'zarf,envelope': '✉️',
  'canta,bag,backpack': '🎒',
  // Electronics and tools
  'telefon,phone': '📱',
  'bilgisayar,laptop,notebook pc,computer': '💻',
  'tablet,ipad': '📱',
  'klavye,keyboard': '⌨️',
  'mouse,fare': '🖱️',
  'yazici,printer,toner,kartus': '🖨️',
  'kumanda,remote,oyun kol,gamepad': '🎮',
  'televizyon,tv,monitor': '📺',
  'kulaklik,kulaklig,headphone': '🎧',
  'kamera,camera': '📷',
  'pil,batarya,battery,powerbank': '🔋',
  'sarj,kablo,adaptor,priz,cable,charger': '🔌',
  'ampul,lamba,bulb,lamp': '💡',
  'fener,flashlight': '🔦',
  'saat,watch,clock': '⌚',
  'matkap,matkab,alet cantasi,drill,tool': '🛠️',
  'cekic,hammer': '🔨',
  'tornavida,screwdriver': '🪛',
  'anahtar,key,keys': '🔑',
  'ingiliz anahtar,wrench': '🔧',
  'vida,civi,somun,screw': '🔩',
  'testere,saw': '🪚',
  'merdiven,ladder': '🪜',
  'utu,iron,gomlek,gomleg,tisort,shirt': '👕',
  // Around the house
  'bardak,bardag,glass': '🥛',
  'kupa,fincan,mug,cup': '☕',
  'tabak,tabag,catal,plate,fork': '🍽️',
  'kasik,kasig,spoon': '🥄',
  'bicak,bicag,knife': '🔪',
  'tencere,tava,pot,pan': '🍳',
  'mum,candle': '🕯️',
  'kibrit,cakmak,cakmag,lighter': '🔥',
  'cicek,ciceg,saksi,plant,flower': '🪴',
  'semsiye,umbrella': '☂️',
  'corap,corab,socks': '🧦',
  'ayakkabi,terlik,terlig,shoe': '👟',
  'yastik,yastig,yorgan,battaniye,nevresim,pillow,blanket': '🛏️',
  'kedi,cat': '🐱',
  'kopek,kopeg,dog': '🐶',
  'oyuncak,oyuncag,toy': '🧸',
  'top,ball': '⚽',
};

const _rooms = {
  'mutfak,mutfag,kitchen': '🍳',
  'buzdolab,fridge': '🧊',
  'kiler,pantry': '🥫',
  'banyo,bath': '🛁',
  'tuvalet,wc,toilet': '🚽',
  'yatak oda,bedroom': '🛏️',
  'salon,oturma,living': '🛋️',
  'cocuk oda,bebek oda,kids': '🧸',
  'calisma,ofis,office,study': '💼',
  'balkon,bahce,teras,garden,balcony': '🪴',
  'garaj,garage': '🚗',
  'depo,bodrum,storage': '📦',
  'camasir,laundry': '🧺',
  'genel,general': '🏠',
};

const _locations = {
  'ev,evi,evim,home,house': '🏠',
  'yurt,daire,apartman,dorm': '🏢',
  'okul,universite,school': '🏫',
  'ofis,is,isyeri,office,work': '💼',
  'yazlik,yazlig,summer': '🏖️',
  'koy,ciftlik,dag evi': '🏡',
  'araba,car,karavan': '🚗',
  'depo,storage': '📦',
};
