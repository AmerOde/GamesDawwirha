import 'models.dart';

/// Whose face goes with a name, so that a new player starts with a picture that
/// fits. It is only a start: they can pick any other.
///
/// The names are looked up on the phone, and are not sent or kept for it.
enum Face {
  man,
  woman;

  /// The face for whoever is called [name]. Null when the name is not known
  /// here, or when both are called that, like «نور» and «رضا».
  static Face? of(String name) {
    // «د. سارة»: a letter alone is no name yet.
    final words = _plain(name).split(' ').skipWhile((w) => w.length < 2).toList();
    if (words.isEmpty) return null;
    if (words.length > 1) {
      if (_two['${words[0]} ${words[1]}'] case final known?) return known;
      if (words[1] == 'الدين' || _father.contains(words[0])) return man;
      if (_mother.contains(words[0])) return woman;
    }
    return _one(words.first);
  }

  /// Whose [portrait] it is, one of [playerAvatars]: a man and a woman take turns.
  static Face on(String portrait) => playerAvatars.indexOf(portrait).isEven ? man : woman;

  static Face? _one(String word) {
    if (_men.contains(word)) return man;
    if (_women.contains(word)) return woman;
    // عبدالرحمن، نورالدين، أبوخالد، بوخالد، امخالد
    if (word.startsWith('عبد') || word.startsWith('abd') || word.endsWith('الدين')) return man;
    for (final (start, face) in const [('ابو', man), ('بو', man), ('ام', woman)]) {
      if (word.startsWith(start) && _known(word.substring(start.length))) return face;
    }
    // الوليد، الريم
    return word.startsWith('ال') ? _one(word.substring(2)) : null;
  }

  static bool _known(String word) => word.startsWith('عبد') || _men.contains(word) || _women.contains(word);

  /// [name] the way it is looked up: only letters, without the signs above and
  /// below them, and with one letter for those that people mix up (أ ا، ة ه، ى ي).
  /// «ساااارة 😍» is «ساره».
  static String _plain(String name) => name
      .toLowerCase()
      .replaceAll(_signs, '')
      .split('')
      .map((c) => _same[c] ?? c)
      .join()
      .replaceAll(_noLetter, ' ')
      .replaceAllMapped(_drawnOut, (m) => m[1]!)
      .trim();

  static final _signs = RegExp(r'[\p{M}ـ]', unicode: true), _noLetter = RegExp('[^ء-يa-z]+'), _drawnOut = RegExp(r'(.)\1\1+');
  static const _same = {'أ': 'ا', 'إ': 'ا', 'آ': 'ا', 'ٱ': 'ا', 'ة': 'ه', 'ى': 'ي', 'ئ': 'ي', 'ی': 'ي', 'ؤ': 'و', 'ک': 'ك'};

  static const _father = {'ابو', 'بو', 'abu', 'abo', 'bu'}, _mother = {'ام', 'um', 'umm', 'om'};

  /// Two words that say more than the first one.
  static const _two = {'نور الهدي': woman, 'زين الشرف': woman, 'ست الحسن': woman, 'زين العابدين': man};

  static final _men = _all(_his), _women = _all(_hers);
  static Set<String> _all(String names) => {for (final name in names.split(' ')) _plain(name)};

  /// Left out because both are called that: نور، جود، رضا، صباح، جهاد، نضال، وسام،
  /// نهاد، ريان، زين، ورد، شمس، مجد، وئام، إحسان، تيسير، إكرام، نسيم، سلام، جوان، صفاء.
  static const _his =
      'أبان أبانوب إبراهيم إبرهيم أجود أحمد أحنف إدريس آدم أدهم أديب أرسلان أرشد أركان آزاد أزهر أسامة إسحاق إسحق أسد آسر أسعد إسلام إسماعيل أسيد أشرف '
      'أصلان أصيل أكثم أكرم أكمل إلياس أمجد أمير أمين أنس أنطوان أنطون أنمار أنور أنيس أواب أوس أويس إياد إياس أيسر إيلي إيليا أيمن إيهاب أيهم أيوب '
      'بابكر بادي بارق باسل باسم باهر بتال بجاد بخيت بدر بدران بدوي بديع براء براق براك براهيم برهان برهوم بسام بسيم بشار بشر بشير بطرس بطي بكر بكري '
      'بلال بندر بهاء بهجت بهيج بولس بيتر بيشوي بيير تامر تحسين تركي تمام تميم توفيق توماس تيم تيمور ثابت ثامر ثائر ثروت ثنيان جابر جاد جازع جاسر جاسم '
      'جاك جبار جبر جبران جبريل جديع جراح جرجس جرير جريس جعفر جلال جلوي جليل جمال جمعان جمعة جميل جواد جودت جورج جوزيف جوني جيمي حاتم حارث حازم حامد '
      'حبيب حجاج حذيفة حربي حزام حسام حسان حسن حسني حسنين حسون حسوني حسيب حسين حكيم حلمي حليم حماد حمادة حمد حمدالله حمدان حمدون حمدي حمزة حمود حمودة '
      'حمودي حميد حميدان حنا حودة حيان حيدر حيدرة خالد خزعل خضر خضير خطاب خلاد خلدون خلف خلفان خليفة خليل خميس خيري داني دانيال داهم داود داوود دحام '
      'دخيل دريد دلشاد دهام ديب ذعار ذكي ذوالفقار ذياب ذيب ذيبان رابح راتب راجح راجي راسم راشد راضي راغب رأفت رافع راكان رامز رامي راني رائد رائف رباح '
      'ربحي ربيع رجائي رجب رزاق رزق رستم رسلان رسمي رشاد رشدي رشيد رضوان رعد رغيد رفعت رفيق رمزي رمضان رواف روني رؤوف رياض ريبوار زاهد زاهر زاهي زايد '
      'زبير زعل زكريا زكرياء زكوان زكي زهران زهير زياد زيد زيدان زيدون زيزو ساجد ساري ساطي سالم سالمين سامان سامح سامر سامي ساهر سائد سبع ستار سجاد سراج '
      'سرحان سردار سركيس سرمد سطام سعد سعدون سعدي سعود سعيد سعيدان سفيان سلطان سلمان سلوم سليم سليمان سمعان سميح سمير سنان سند سهل سهيل سوران سومر سويلم '
      'سياف سيد سيف شادي شافي شاكر شالح شاهر شاهين شايع شبلي شبيب شجاع شحاتة شحادة شداد شربل شريف شعبان شعيب شفيق شكري شكيب شلاش شمعون شهاب شهم شوقي '
      'شوكت شيركو صابر صادق صافي صالح صايل صبحي صبري صخر صدام صدقي صديق صفوان صفوت صفي صقر صلاح صهيب صياح ضاحي ضاري ضرار ضرغام ضياء ضيف ضيفالله طارق '
      'طالب طامي طاهر طحنون طراد طلال طلحة طلعت طه طوني طيب ظافر ظاهر عابد عادل عارف عاصف عاصم عاطف عامر عائد عايش عائض عبادة عبادي عباس عبدي عبود عبودي '
      'عبوسي عبيد عبيدة عتبة عتيق عثمان عدنان عدي عربي عرفات عرفة عروة عزام عزان عزت عزمي عزوز عزوزي عزيز عساف عسكر عصام عطا عطاالله عطالله عطية عفيف '
      'عقاب عقبة عقلة عقيل عكرمة علاء علاوي علوان علوش علي عليوي عماد عمار عمر عمران عمرو عمور عموري عمير عناد عنتر عواد عودة عوض عون عوني عويد عويس '
      'عويض عياد عيد عيدان عيدروس عيسى عيضة غازي غالب غانم غدي غريب غزوان غسان غصاب غنام غياث غيث فادي فارس فارع فاروق فاضل فالح فاهد فائز فايق فتح فتحي '
      'فخري فراج فراس فرج فرحان فرنسيس فريد فضل فضيل فكري فلاح فهد فهمي فهودي فهيد فهيم فؤاد فواز فوزات فوزي فيحان فيصل فيليب قابوس قاسم قائد قبلان '
      'قتادة قتيبة قحطان قدري قدور قرني قصي قيس كارم كاسر كاظم كامل كاوا كايد كرار كرم كريم كساب كمال كميل كنان كنعان كيرلس كيمو لاحق لافي لبيب لخضر '
      'لطفي لطيف لقمان لورنس لؤي ليث ماجد مارك مارون ماريو مازن ماضي مالك مأمون مانع ماهر مايكل مبارك مبروك متعب مثنى مجاهد مجدي مجيد محبوب محرم محسن '
      'محفوظ محمد محمود محي محيميد محيي مختار مدحت مراد مرتضى مرزوق مرسي مرشد مرعي مرهف مرهون مروان مزيد مساعد مسرور مسعد مسعود مسفر مسلط مسلم مسند '
      'مشاري مشبب مشعان مشعل مشهور مشير مصباح مصطفى مصعب مصلح مضر مطر مطشر مطلق مطيع مظفر معاذ معاوية معتز معتصم معتوق معجب معروف معمر معن معيض معين '
      'مفرح مفلح مفيد مقبل مقتدى مقداد مقرن مكرم ملهم ممدوح مناحي مناف منتصر منتظر منذر منصف منصور منهل منيب منير منيع منيف مهاب مهدي مهران مهنا مهند '
      'مهيب مهيمن مودي موريس موسى موفق مولود مؤمن مؤنس مؤيد ميثم ميخائيل ميدو ميسرة ميشال ميشيل ميلاد ناجح ناجي نادر ناصر ناصيف ناظم نافع نامق ناهض نايف '
      'نائل نبهان نبيل نجدت نجدي نجم نجيب نديم نذير نزار نزيه نشأت نشمي نصار نصر نصري نصير نظمي نعمان نعيم نقولا نمر نهار نهيان نواف نوح نوري نوزاد نوفل '
      'نيقولا نيكولا هادي هارون هاشم هاني هايف هائل هتان هجرس هذال هزاع هشام هلال هلالي هليل همام هواري هود هوشيار هيثم واثق واصف وافي وائل وجدي وجيه '
      'وحيد وديع وسيم وصفي وضاح وليام وليد وهبي وهيب ياسر ياسين يامن يامين ياور يحي يحيى يزن يزيد يشار يعرب يعقوب يقظان يمان ينال يوحنا يوسف يوشع يونس '
      // At home.
      'بابا بابي أبوي أبي والدي يبه جد جدو جدي سيدو سيدي عم عمو عمي خال خالو خالي أخوي أخي ولد ولدي ابني زوجي خطيبي صاحبي صديقي شيخ حاج حجي أستاذ دكتور '
      'مهندس '
      // In Latin letters.
      'abood aboud adam adel adnan ahmad ahmed ahmet ali ameen ameer amer amin amir amjad ammar anas anthony anwar ashraf ayham ayman ayoub ayyoub bader '
      'badr baker bakr bandar basel bashar basil bassam bilal charbel daniel daoud david dawood ehab elias elie emad essam eyad fadi fahad fahd faisal '
      'fares farid faris farooq farouk faysal firas fouad fuad george ghaith ghassan ghazi hadi haider haitham hakim hamad hamdan hamed hammoud hammoudi '
      'hamza hamzah hani hasan hassan hatem hayder hazem hesham hisham hossam husain husam hussain hussein ibraheem ibrahim ihab imad isa ismail issa '
      'issam iyad jaber jad jalal jamal jameel jasem jassim jawad john joseph kamal karam kareem karim khalaf khaled khalid khalil laith layth loai '
      'louay luay maher mahmood mahmoud majed majid malek malik mamoun mansoor mansour mark maroun marwan mazen mehmet meshaal meshal meshari michael '
      'michel mido mike mishal mishari moamen moatasem moath moayad moaz mohamad mohamed mohammad mohammed mohannad momen monther mostafa mourad mousa '
      'muath muaz mubarak muhammad muhammed muhannad munther murad musa mustafa mutasem mutasim mutaz nabil nadeem nader naeem naif naji najib naser '
      'nasser nawaf nayef nimer nizar nooh obada obaida omar omran osama osman othman paul peter pierre qais qasem qusai qutaiba raad rabee rabih raed '
      'rafat ragheb rakan ramadan rami ramzi rashad rashed rashid riyad saad saeed said saif sajad sajjad salah salama saleh salem salim salman samer '
      'sami samir saqer saqr saud sayed seif shadi shaker sharif sofian sufian suhaib sulaiman suleiman sultan taha talal talib tamer tamim tarek tareq '
      'tariq tawfiq thamer tony turki umar usama wael waleed walid waseem wassim yahia yahya yamen yaseen yaser yasin yasser yazan yazeed yazid yosef '
      'younes younis yousef yousif youssef yusuf zaid zakaria zakariya zaki zayed zeid zeyad ziad ziyad zuhair';

  static const _hers =
      'ابتسام ابتهاج ابتهال أبرار آثار أثير أحلام إخلاص أديبة أروى أريام أريانا أريج أزهار استبرق إسرا إسراء أسرار أسما أسماء أسمهان آسيا أسيل أشجان '
      'إشراق إشراقة أشواق أصالة أصايل أضواء أطياف اعتدال أفراح أفنان أفين آلاء ألما ألماس ألماسة إلهام إليسا إليسار ألين ألينا آمال أماني أمجاد أمل آمنة '
      'أمنيات أمنية أميرة أميمة أمينة انتصار إنجي أنسام انشراح إنصاف إنعام أنغام أنفال أنهار أنوار أنيسة أوراد آيات إيثار أيسل إيفا إيفلين إيفون إيلا '
      'إيلاف أيلول آيلين إيلينا إيمان إيمي إيناس آية بادية باسمة بانة بتول بثينة بخيتة بدرية بدور برديس برلنتي بريهان بسملة بسمة بسنت بشائر بشرى بلسم '
      'بلقيس بنان بندري بنين بهيجة بهيرة بهية بوران بوسي بيان بيسان بيلسان تالا تالة تاليا تالين تامارا تبارك ترف ترفة تركية تسنيم تغريد تقوى تمارا '
      'تماضر تهاني توجان توحيدة توليب تولين تيا تيما تيماء ثريا ثناء ثويبة جازي جازية جاكلين جفرا جلنار جليلة جمانة جميلة جنا جنات جنان جنة جنى جهان '
      'جهينة جوانا جواهر جودي جوري جورية جوزاء جوزفين جولي جوليا جوليانا جومانا جوهرة جويرية جيدا جيداء جيسيكا جيني جيهان حبيبة حسنا حسناء حسنة حسنية '
      'حسيبة حصة حفصة حفيظة حلا حليمة حمامة حمدة حميدة حنان حنونة حنين حواء حور حورا حوراء حورية حياة حيفا خاتون ختام خدوج خدوجة خديجة خزامى خلود خولا '
      'خولة خيرة خيرية دارين داليا داليدا دانا دانة دانيا دانية درر درة دعا دعاء دعد دلال دليلة دنيا دولت ديالا ديانا ديم ديما ديمة دينا ذكرى ذكريات '
      'رابعة رابية راغدة راما راندا رانيا رانية راوية رائدة ربا رباب ربى ربيحة رتاج رتال رتيل رجاء رجوة رحاب رحمة رزان رسل رسيل رشا رشيدة رضوى رغد رغداء '
      'رغدة رفاه رفعة رفقة رفيدة رفيف رقية رماس رمزية رنا رناد رند رندا رندة رنيم رنين رهام رهف رواء روابي روان روجينا رودينا رورو روري روز روزا روزالين '
      'روزان روزي روضة روعة روفيدا رولا رونق رؤى رؤيا رويدة ريا ريانة ريتا ريتاج ريتال ريتان ريحانة ريري ريف ريم ريما ريماس ريناد ريناس ريهام ريوف '
      'زاهرة زاهية زبيدة زكية زلفى زليخة زمرد زمردة زمزم زهرا زهراء زهرة زهور زهوة زهيرة زيزي زينا زينات زينب زينة ساجدة سارا سارة سالي سامية ساندرا سبأ '
      'سجا سجى سحر سدرا سدرة سديم سدين سعاد سعدية سعيدة سكينة سلاف سلافة سلسبيل سلمى سلوى سما سماء سماح سماهر سماهير سمر سمراء سمو سميحة سميرة سمية سنا '
      'سناء سندس سها سهاد سهام سهر سهى سهير سهيلة سوزان سوزي سوسن سوسو سولاف سونيا سيدرا سيرين سيلا سيلفا سيليا سيلين سيلينا سيما شادن شادية شاكيرا شام '
      'شاهندة شاهيناز شجون شذا شذى شروق شريفة شريهان شفاء شفيقة شما شماء شمايل شمسة شمة شموخ شهد شهرزاد شهلا شهلاء شهناز شهيرة شهيناز شوشو شوق شوقية '
      'شيخة شيري شيرين شيلان شيما شيماء شيهانة صابرة صابرين صالحة صبا صبحية صبرية صديقة صفية صوفي صوفيا صيتة ضحى ضي طاهرة طيبة طيف ظبية عالية عائدة '
      'عائشة عبق عبلة عبير عتاب عدلة عذاري عذبة عذراء عذوب عروب عزة عزيزة عشتار عفاف عفت عفراء علا عليا علياء عنود عهد عهود عواطف عوشة عيشة غادا غادة '
      'غالية غدير غرام غزل غزلان غزيل غصون غفران غلا غنوة غنى غنيمة غيدا غيداء فاتن فاتنة فاديا فادية فاطمة فاطيما فايزة فتحية فتون فتيحة فجر فدوى فرح '
      'فرحة فردوس فريال فريدة فضة فضيلة فطوم فطومة فطيم فكرية فلك فلة فلوة فوز فوزة فوزية فوفو فيروز فيفي فيفيان فيكتوريا قمر قوت كاترين كاتيا كاثرين '
      'كادي كارلا كارما كارمن كارول كارين كارينا كاميليا كرمل كرمة كريستين كريستينا كريمان كريمة كفاية كلارا كلثوم كندا كندة كنزة كنزي كوثر كوكب كيتي '
      'كيندا لارا لارين لالة لانا لبابة لبنى لبيبة لجين لطيفة لما لمار لمعة لمى لميا لمياء لميس لوجين لورا لورين لولا لولو لولوة لونا ليا ليال ليالي '
      'ليان ليزا ليلا ليلاس ليلى ليليا ليليان لين لينا ليندا لينة ماجدة ماجي مادلين مارغريت مارلين ماري ماريا ماريان مارينا مارية ماسة ماهيتاب ماهينور '
      'مايا مايسة مبروكة مجدولين محاسن مديحة مرام مرجانة مرح مرفت مرمر مروة مروى مريام مريانا مريم مزاهر مزن مزنة مزون مستورة مسرة مسعدة مسك مشاعل '
      'معصومة مكة ملاك ملك ملكة ملوك مليكة منار منال مناهل منتهى منة منوة منى منيرة منيفة مها مهجة مهرة مهيرة مواهب موزة موضي مؤمنة موناليزا مي ميا '
      'ميادة ميار مياسة ميثا ميثاء ميرا ميرال ميراي ميرفت ميرنا ميرهان ميريام ميريهان ميس ميسا ميساء ميسان ميسم ميسون ميعاد ميلا ميليسا ميلينا ميمونة '
      'ميمي ناتالي ناتاليا ناجية نادرة ناديا نادين نادية ناردين ناريمان نازدار نازك نازلي نانا نانسي ناهد ناهدة ناي نايا نايفة نائلة نبأ نبيلة نبيهة '
      'نتالي نجاة نجلا نجلاء نجمة نجود نجوى نداء ندى نرجس نرمين نزهة نسايم نسرين نسمة نسيبة نشوى نصيرة نعمت نعيمة نغم نفيسة نها نهال نهاية نهلة نهى نهيل '
      'نوارة نوال نورا نوران نورة نورهان نورين نورية نوسة نوف نوير نيرمين نيرة نيروز نيفين نيللي نينا نينار هاجر هادية هالة هانم هانيا هايدي هبة هتون '
      'هدباء هدى هديل هدية هزار هلا همس همسة هنا هناء هنادي هند هنوف هوازن هويدا هيا هيام هيفا هيفاء هيفين هيلانة هيلدا هيلة هيلين وتين وجد وجنات وجيهة '
      'وداد وديان وديعة وديمة وردة وريف وسمية وسن وسيلة وسيمة وصال وصايف وضحة وضحى وعد وفاء ولاء ولادة وهج وهيبة يارا يازية ياسمين ياسمينا يافا ياقوت '
      'يسرا يسرية يقين يمامة يمنى يمينة '
      // At home.
      'ماما مامي أمي والدتي يمه جدة جدتي تيتا تيتة ستي ستو عمة عمتي عمتو خالة خالتي خالتو أختي بنت بنتي ابنتي زوجتي خطيبتي صاحبتي صديقتي حاجة حجة أستاذة '
      'دكتورة مهندسة معلمة أبلة مدام '
      // In Latin letters.
      'abeer abir afnan ahlam aisha amal amani ameera amina amira amna anna areej arwa aseel asia asma asmaa aya ayah ayat ayesha aysha basma batool '
      'batoul bayan bodour boshra budoor bushra celine christina dalal dalia dalya dana danah dania deema deena diana dima dina doaa duaa elissa eman '
      'enas esraa eva fairouz fairuz fajr farah fatema faten fatima fatimah fatin fatma fatom feryal ghada ghadeer ghaida ghazal ghena ghina hadeel '
      'hadil haifa hala hana hanaa hanan haneen hanin haya hayat hayfa heba hend hessa hiba hind hissa hoda huda iman inas israa jameela jamila jana '
      'janna jannah jawaher joory jori joumana jouri julia jumana kadi kareema karima kawthar khadeeja khadija khloud kholoud khulood kinda laila lama '
      'lamar lamees lamia lamya lana lara lateefa latifa layan layla leena leila leyan lia lila lina linda lolo loubna loujain lubna lujain lulu lulwa '
      'lynn maha mai mais maisa malak mama manal manar maria mariam mariana mariem marina mariyam marwa maryam may maya mayada mays maysa maysoon meera '
      'merna mira miriam mirna mona monira muna muneera munira nada nadeen nadia nadin nadine nahla najat najla najwa nancy natalie nawal nermeen nermin '
      'nesreen nina nisreen noha noof noora nora norah nouf noura nourah nuha raghad rahaf rahma rahmah rama rana rand randa raneem raneen rania ranim '
      'rasha rawan razan reem reema reemas reham renad retaj riham rim rima rinad rita ritaj roaa rola rosa rose rouba roula ruba rula ruqayya sabreen '
      'sabrina sadeem safiya sajeda sajida sally salma samar sameera samia samira sana sanaa sara sarah sarra sawsan seham selin shaden shahad shahd '
      'shaikha shaima shaimaa shatha shereen shirin shorouq shoug shrouq sidra siham sofia soha somaya sondos sophia souad suad suha sumaya susan suzan '
      'taghreed tala taleen talia talin tamara tasneem tasnim thuraya tuqa waad wafa wafaa walaa widad yafa yara yasmeen yasmin yasmina yasmine yumna '
      'yusra zahra zahraa zahrah zaina zainab zaynab zeina zeinab zena zina';
}
