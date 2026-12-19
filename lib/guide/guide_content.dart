import 'guide_model.dart';

/// The in-app user manual. Every text exists in English and Burmese.
/// Button names follow the app's own labels.
const List<GuideChapter> guideChapters = [
  // ------------------------------------------------------------------
  GuideChapter(
    id: 'welcome',
    icon: 'home',
    title: Bi('Welcome', 'ကြိုဆိုပါတယ်'),
    summary: Bi(
      'What the app does and how it is laid out',
      'အက်ပ်ဘာလုပ်ပေးသလဲ၊ ဘယ်လိုစီစဉ်ထားလဲ',
    ),
    pages: [
      GuidePage(
        icon: 'info',
        title: Bi('Your money, on your phone', 'သင့်ငွေကြေး၊ သင့်ဖုန်းထဲမှာ'),
        body: Bi(
          'Expense Tracker records the money you receive and spend, helps you plan the month and keeps everything on this phone. Nothing is sent to a server and no account is needed.',
          'Expense Tracker က သင်လက်ခံတဲ့ငွေနဲ့ သုံးတဲ့ငွေကို မှတ်တမ်းတင်ပေးပြီး လကို စီစဉ်ဖို့ ကူညီပါတယ်။ အားလုံးကို ဒီဖုန်းထဲမှာပဲ သိမ်းထားပါတယ်။ server ကို ဘာမှမပို့ပါဘူး၊ အကောင့်လည်း မလိုပါဘူး။',
        ),
        tip: Bi(
          'Because the data lives only on the phone, make a backup now and then (see the chapter "Backup & restore").',
          'ဒေတာက ဖုန်းထဲမှာပဲ ရှိတာမို့ တစ်ခါတလေ backup ထုတ်ထားပါ ("Backup နှင့် ပြန်လည်ရယူခြင်း" အခန်းကို ကြည့်ပါ)။',
        ),
      ),
      GuidePage(
        icon: 'home',
        title: Bi('The five tabs', 'အောက်ခြေ tab ငါးခု'),
        body: Bi(
          'The bar at the bottom switches between the five main screens.',
          'အောက်ခြေ bar ကနေ အဓိကစာမျက်နှာ ငါးခုကို ပြောင်းကြည့်နိုင်ပါတယ်။',
        ),
        steps: [
          Bi(
            'Home: your transactions of the month and your balance.',
            'အိမ်: ဒီလရဲ့ စာရင်းတွေနဲ့ လက်ကျန်ငွေ။',
          ),
          Bi(
            'Stats: charts, insights and reports.',
            'စာရင်းဇယား: chart၊ insight နဲ့ အစီရင်ခံစာ။',
          ),
          Bi(
            'Debts: money you lent or borrowed.',
            'အကြွေးစာရင်း: ချေးထားတဲ့ငွေ၊ ချေးယူထားတဲ့ငွေ။',
          ),
          Bi(
            'Budget: how much you can safely spend per day.',
            'ဘတ်ဂျက်: တစ်ရက်ကို လုံခြုံစွာ ဘယ်လောက်သုံးနိုင်လဲ။',
          ),
          Bi(
            'Settings (the gear on Home): wallets, categories, backup, security and more.',
            'ဆက်တင်များ (ပင်မစာမျက်နှာပေါ်က gear icon): ပိုက်ဆံအိတ်၊ အမျိုးအစား၊ backup၊ လုံခြုံရေးနဲ့ အခြား။',
          ),
        ],
        tryIt: TryTarget.tabHome,
      ),
      GuidePage(
        icon: 'add',
        title: Bi('The + button', '+ ခလုတ်'),
        body: Bi(
          'The round + button is in the middle of the bottom bar. It adds a transaction; when the Debts tab is open it adds a debt.',
          'အောက်ခြေ bar အလယ်မှာ အဝိုင်း + ခလုတ်ရှိပါတယ်။ စာရင်းထည့်ပါတယ်၊ အကြွေးစာရင်း tab ဖွင့်ထားရင်တော့ အကြွေးထည့်ပါတယ်။',
        ),
        tip: Bi(
          'Press and hold the app icon on your home screen to jump straight to "Add expense" or "Add income".',
          'ဖုန်းမျက်နှာပြင်ပေါ်က အက်ပ်ရဲ့ icon ကို ကြာကြာနှိပ်ရင် "ထွက်ငွေထည့်ရန်" သို့မဟုတ် "ဝင်ငွေထည့်ရန်" ကို တန်းသွားနိုင်ပါတယ်။',
        ),
        tryIt: TryTarget.addTransaction,
      ),
      GuidePage(
        icon: 'lock',
        title: Bi(
          'Language, currency and this guide',
          'ဘာသာစကား၊ ငွေကြေးနဲ့ ဒီလမ်းညွှန်',
        ),
        body: Bi(
          'Open Settings to switch between English and Burmese and to change the currency symbol. This guide is always available there under "User Guide", and many screens have a ? button that opens the matching chapter.',
          'ဆက်တင်များထဲမှာ အင်္ဂလိပ်/မြန်မာ ဘာသာစကားနဲ့ ငွေကြေးသင်္ကေတကို ပြောင်းနိုင်ပါတယ်။ ဒီလမ်းညွှန်ကိုလည်း ဆက်တင်များထဲက "အသုံးပြုနည်းလမ်းညွှန်" မှာ အမြဲတွေ့နိုင်ပြီး စာမျက်နှာအများအပြားမှာ ? ခလုတ်နှိပ်ရင် သက်ဆိုင်ရာအခန်းကို ဖွင့်ပေးပါတယ်။',
        ),
        tryIt: TryTarget.tabSettings,
      ),
    ],
  ),
  // ------------------------------------------------------------------
  GuideChapter(
    id: 'add',
    icon: 'add',
    title: Bi('Adding transactions', 'စာရင်းထည့်ခြင်း'),
    summary: Bi(
      'Expenses, income, smart fill, notes, photos, templates',
      'ထွက်ငွေ၊ ဝင်ငွေ၊ အလိုအလျောက်ဖြည့်ခြင်း၊ မှတ်ချက်၊ ဓာတ်ပုံ၊ ပုံစံခွက်',
    ),
    pages: [
      GuidePage(
        icon: 'add',
        title: Bi('Add an expense or income', 'ထွက်ငွေ/ဝင်ငွေ ထည့်ခြင်း'),
        body: Bi(
          'Every entry has a type, a title, an amount, a category, a wallet and a date.',
          'စာရင်းတိုင်းမှာ အမျိုးအစား (ဝင်/ထွက်)၊ ခေါင်းစဉ်၊ ပမာဏ၊ category၊ ပိုက်ဆံအိတ်နဲ့ ရက်စွဲ ပါပါတယ်။',
        ),
        steps: [
          Bi('Tap the + button.', '+ ခလုတ်ကို နှိပ်ပါ။'),
          Bi(
            'Choose "Expense" or "Income" at the top.',
            'ထိပ်မှာ "ထွက်ငွေ" သို့မဟုတ် "ဝင်ငွေ" ကို ရွေးပါ။',
          ),
          Bi(
            'Type a title, for example "Lunch".',
            'ခေါင်းစဉ်ရိုက်ပါ၊ ဥပမာ "နေ့လည်စာ"။',
          ),
          Bi(
            'Type the amount. Numbers like 1,500 or Burmese digits both work.',
            'ပမာဏရိုက်ပါ။ 1,500 လို comma ပါတာ၊ မြန်မာဂဏန်းတွေလည်း ရပါတယ်။',
          ),
          Bi(
            'Pick the category and the wallet, and the date if it was not today.',
            'category နဲ့ ပိုက်ဆံအိတ်ကို ရွေးပါ၊ ဒီနေ့မဟုတ်ရင် ရက်စွဲကိုလည်း ရွေးပါ။',
          ),
          Bi('Tap "Save".', '"သိမ်းဆည်းပါ" ကို နှိပ်ပါ။'),
        ],
        tip: Bi(
          'If something is missing the app shows a red message at the bottom instead of silently doing nothing.',
          'တစ်ခုခု ပျက်နေရင် ဘာမှမလုပ်ဘဲ မနေပါဘူး၊ အောက်မှာ အနီရောင်စာတမ်းပြပါတယ်။',
        ),
        tryIt: TryTarget.addTransaction,
      ),
      GuidePage(
        icon: 'tip',
        title: Bi(
          'Smart fill from your history',
          'မှတ်တမ်းကနေ အလိုအလျောက်ဖြည့်ခြင်း',
        ),
        body: Bi(
          'When you type a title you used before, the app fills in the usual category, wallet and amount and shows "Filled from your history". Anything you choose yourself is never overwritten.',
          'အရင်သုံးဖူးတဲ့ ခေါင်းစဉ်ကို ရိုက်လိုက်ရင် ပုံမှန်သုံးနေကျ category၊ ပိုက်ဆံအိတ်၊ ပမာဏကို အက်ပ်က ဖြည့်ပေးပြီး "သင့်မှတ်တမ်းအရ ဖြည့်ပေးထားသည်" လို့ ပြပါတယ်။ ကိုယ်တိုင်ရွေးထားတာကိုတော့ ဘယ်တော့မှ ပြန်မပြောင်းပါဘူး။',
        ),
        steps: [
          Bi(
            'Start typing a title, or pick one from the suggestions.',
            'ခေါင်းစဉ် စရိုက်ပါ၊ ဒါမှမဟုတ် အကြံပြုစာရင်းထဲက ရွေးပါ။',
          ),
          Bi(
            'Check the filled-in fields and change what is not right.',
            'ဖြည့်ပေးထားတာတွေကို စစ်ပြီး မှားနေတာကို ပြင်ပါ။',
          ),
        ],
        tip: Bi(
          'It learns from your last two years of entries, so the more you use it the better it guesses.',
          'နောက်ဆုံး ၂ နှစ်စာ စာရင်းတွေကနေ သင်ယူတာမို့ ပိုသုံးလေ ပိုတိကျလေပါပဲ။',
        ),
      ),
      GuidePage(
        icon: 'tip',
        title: Bi('Notes and receipt photos', 'မှတ်ချက်နဲ့ ပြေစာဓာတ်ပုံ'),
        body: Bi(
          'Add a note to remember details, and attach a photo of the receipt.',
          'အသေးစိတ်မှတ်ထားဖို့ မှတ်ချက်ထည့်နိုင်ပြီး ပြေစာဓာတ်ပုံကိုလည်း တွဲထားနိုင်ပါတယ်။',
        ),
        steps: [
          Bi(
            'In the add screen, type in the "Notes" box.',
            'စာရင်းထည့်ရာမှာ "မှတ်ချက်" ကွက်ထဲ ရိုက်ပါ။',
          ),
          Bi(
            'Under "Receipt" tap the camera to take a photo, or the picture icon to choose one from the gallery.',
            '"ပြေစာ" အောက်က ကင်မရာကို နှိပ်ပြီး ဓာတ်ပုံရိုက်ပါ၊ ဒါမှမဟုတ် ပုံ icon နဲ့ gallery ထဲက ရွေးပါ။',
          ),
          Bi(
            'Tap the x on the photo to remove it.',
            'ပုံပေါ်က x ကိုနှိပ်ရင် ဖယ်ရှားပါတယ်။',
          ),
        ],
        tip: Bi(
          'Photos stay on this phone. They are not encrypted and are not included in JSON backups.',
          'ဓာတ်ပုံတွေက ဒီဖုန်းထဲမှာပဲ ရှိပါတယ်။ encrypt မလုပ်ထားသလို JSON backup ထဲလည်း မပါပါဘူး။',
        ),
      ),
      GuidePage(
        icon: 'recurring',
        title: Bi(
          'Templates and repeating an entry',
          'ပုံစံခွက်နဲ့ စာရင်းထပ်ထည့်ခြင်း',
        ),
        body: Bi(
          'For things you buy again and again, save a template and add it in one tap.',
          'ထပ်ခါထပ်ခါ ဝယ်တဲ့အရာတွေအတွက် ပုံစံခွက်သိမ်းထားပြီး တစ်ချက်နှိပ်ရုံနဲ့ ထည့်နိုင်ပါတယ်။',
        ),
        steps: [
          Bi(
            'Fill in the add screen and tap "Save as Template".',
            'စာရင်းထည့်စာမျက်နှာကို ဖြည့်ပြီး "ပုံစံခွက်အဖြစ်သိမ်းရန်" ကို နှိပ်ပါ။',
          ),
          Bi(
            'Next time, the template appears as a chip at the top of the add screen. Tap it to fill the form.',
            'နောက်တစ်ခါ ပုံစံခွက်က စာရင်းထည့်စာမျက်နှာထိပ်မှာ chip အဖြစ်ပေါ်လာပါမယ်။ နှိပ်ရင် ဖောင်ကို ဖြည့်ပေးပါတယ်။',
          ),
          Bi(
            'Settings → Money Setup → Templates lists them all. Tap "+" on a row to add it right now.',
            'ဆက်တင်များ → ငွေကြေးစီစဉ်မှု → ပုံစံခွက်များ မှာ အားလုံးကို တွေ့ပါမယ်။ အတန်းတစ်ခုပေါ်က "+" ကို နှိပ်ရင် ယခုပဲ ထည့်ပေးပါတယ်။',
          ),
          Bi(
            'On any entry, tap its round icon and choose "Repeat today" to copy it with today\'s date.',
            'စာရင်းတစ်ခုရဲ့ အဝိုင်း icon ကိုနှိပ်ပြီး "ယနေ့ထပ်ထည့်ရန်" ကို ရွေးရင် ဒီနေ့ရက်စွဲနဲ့ ကူးထည့်ပေးပါတယ်။',
          ),
        ],
        tryIt: TryTarget.templates,
      ),
      GuidePage(
        icon: 'info',
        title: Bi(
          'Edit, delete and undo',
          'ပြင်ခြင်း၊ ဖျက်ခြင်းနဲ့ ပြန်ယူခြင်း',
        ),
        body: Bi(
          'Tap an entry to edit it. Swipe it to delete it; a message with "Undo" appears for a few seconds.',
          'စာရင်းကိုနှိပ်ရင် ပြင်နိုင်ပါတယ်။ ဘေးသို့ ပွတ်ဆွဲရင် ဖျက်ပြီး စက္ကန့်အနည်းငယ်ကြာ "ပြန်ရန်" ပါတဲ့ စာတမ်းပေါ်ပါတယ်။',
        ),
        tip: Bi(
          'Transfers between wallets cannot be edited: delete them and add again. Deleting one side removes both.',
          'ပိုက်ဆံအိတ်အချင်းချင်း ငွေလွှဲတာကို မပြင်နိုင်ပါ၊ ဖျက်ပြီး ပြန်ထည့်ပါ။ တစ်ဖက်ကိုဖျက်ရင် နှစ်ဖက်လုံး ပျက်ပါတယ်။',
        ),
      ),
    ],
  ),
  // ------------------------------------------------------------------
  GuideChapter(
    id: 'home',
    icon: 'search',
    title: Bi(
      'Reading Home, search and filter',
      'အိမ်စာမျက်နှာ၊ ရှာဖွေခြင်းနဲ့ စစ်ထုတ်ခြင်း',
    ),
    summary: Bi(
      'Months, days, balance, search, advanced filter',
      'လ၊ ရက်၊ လက်ကျန်၊ ရှာဖွေခြင်း၊ အဆင့်မြင့် filter',
    ),
    pages: [
      GuidePage(
        icon: 'home',
        title: Bi('Months, days and the balance', 'လ၊ ရက်နဲ့ လက်ကျန်ငွေ'),
        body: Bi(
          'The top of Home shows the selected month with your income, expenses and what is left.',
          'အိမ်စာမျက်နှာထိပ်မှာ ရွေးထားတဲ့လရဲ့ ဝင်ငွေ၊ ထွက်ငွေနဲ့ ကျန်တာကို ပြပါတယ်။',
        ),
        steps: [
          Bi(
            'Use the arrows next to the month name to go to the previous or next month.',
            'လနာမည်ဘေးက မြား (arrow) တွေနဲ့ ရှေ့လ/နောက်လကို သွားပါ။',
          ),
          Bi(
            'Tap the month name to pick one single day.',
            'လနာမည်ကိုနှိပ်ပြီး တစ်ရက်တည်းကို ရွေးနိုင်ပါတယ်။',
          ),
          Bi(
            'Transfers between wallets are not counted as income or expense.',
            'ပိုက်ဆံအိတ်အချင်းချင်း ငွေလွှဲတာကို ဝင်ငွေ/ထွက်ငွေအဖြစ် မရေတွက်ပါ။',
          ),
        ],
        tip: Bi(
          'The eye icon hides all amounts (Privacy mode). Tap it again to show them.',
          'မျက်လုံး icon က ပမာဏအားလုံးကို ဖုံးထားပါတယ် (ကိုယ်ရေးလုံခြုံမှုမုဒ်)။ ထပ်နှိပ်ရင် ပြန်ပြပါတယ်။',
        ),
        tryIt: TryTarget.tabHome,
      ),
      GuidePage(
        icon: 'search',
        title: Bi('Search', 'ရှာဖွေခြင်း'),
        body: Bi(
          'Tap the magnifier and type. The list shows entries whose title, category, wallet or note contains your text, and the totals follow the result.',
          'မှန်ဘီလူးကိုနှိပ်ပြီး ရိုက်ပါ။ ခေါင်းစဉ်၊ category၊ ပိုက်ဆံအိတ် သို့မဟုတ် မှတ်ချက်ထဲမှာ ရိုက်တဲ့စာပါတဲ့ စာရင်းတွေကို ပြပြီး စုစုပေါင်းတွေလည်း ရလဒ်အတိုင်း ပြောင်းပါတယ်။',
        ),
      ),
      GuidePage(
        icon: 'search',
        title: Bi('Advanced filter', 'အဆင့်မြင့် filter'),
        body: Bi(
          'The filter button narrows the list by several things at once.',
          'filter ခလုတ်က အချက်များစွာနဲ့ တစ်ပြိုင်နက် စာရင်းကို ကျဉ်းအောင် စစ်ပေးပါတယ်။',
        ),
        steps: [
          Bi(
            'Tap the filter button (three sliders) at the top.',
            'ထိပ်က filter ခလုတ် (လျှောတန်း သုံးခု) ကို နှိပ်ပါ။',
          ),
          Bi(
            'Choose the type, categories, wallets, a minimum and maximum amount, and a date range.',
            'အမျိုးအစား၊ category များ၊ ပိုက်ဆံအိတ်များ၊ အနည်းဆုံး/အများဆုံးပမာဏနဲ့ ရက်အပိုင်းအခြားကို ရွေးပါ။',
          ),
          Bi(
            'Tap "Apply". A small number on the button tells how many conditions are on.',
            '"အသုံးချရန်" ကို နှိပ်ပါ။ ခလုတ်ပေါ်က နံပါတ်အသေးလေးက ဘယ်နှစ်ခု ဖွင့်ထားလဲ ပြပါတယ်။',
          ),
          Bi(
            '"Reset" clears everything.',
            '"ပြန်စရန်" က အားလုံးကို ရှင်းပေးပါတယ်။',
          ),
        ],
        tip: Bi(
          'A date range replaces the month selector, so you can look at several months together.',
          'ရက်အပိုင်းအခြားက လရွေးတာကို အစားထိုးတာမို့ လများစွာကို တစ်ပြိုင်နက် ကြည့်နိုင်ပါတယ်။',
        ),
      ),
      GuidePage(
        icon: 'info',
        title: Bi('Entry details', 'စာရင်းအသေးစိတ်'),
        body: Bi(
          'Tap the round icon of an entry to see its details, note and receipt photo. There you can "Repeat today" or "Save as Template".',
          'စာရင်းတစ်ခုရဲ့ အဝိုင်း icon ကိုနှိပ်ရင် အသေးစိတ်၊ မှတ်ချက်နဲ့ ပြေစာဓာတ်ပုံကို မြင်ရပါမယ်။ ဒီမှာ "ယနေ့ထပ်ထည့်ရန်" သို့မဟုတ် "ပုံစံခွက်အဖြစ်သိမ်းရန်" လုပ်နိုင်ပါတယ်။',
        ),
      ),
    ],
  ),
  // ------------------------------------------------------------------
  GuideChapter(
    id: 'wallets',
    icon: 'wallet',
    title: Bi('Wallets and transfers', 'ပိုက်ဆံအိတ်နဲ့ ငွေလွှဲခြင်း'),
    summary: Bi(
      'Cash, KBZPay, banks and moving money between them',
      'ငွေသား၊ KBZPay၊ ဘဏ်နဲ့ အချင်းချင်း ငွေလွှဲခြင်း',
    ),
    pages: [
      GuidePage(
        icon: 'wallet',
        title: Bi('What a wallet is', 'ပိုက်ဆံအိတ်ဆိုတာ'),
        body: Bi(
          'A wallet is any place where your money sits: cash, KBZPay, AYA Pay, a bank account. Every entry belongs to one wallet, so each wallet has its own balance.',
          'ပိုက်ဆံအိတ်ဆိုတာ ပိုက်ဆံထားတဲ့နေရာတိုင်းပါ၊ ငွေသား၊ KBZPay၊ AYA Pay၊ ဘဏ်အကောင့်စသဖြင့်။ စာရင်းတိုင်းက ပိုက်ဆံအိတ်တစ်ခုနဲ့ သက်ဆိုင်တာမို့ ပိုက်ဆံအိတ်တစ်ခုချင်းစီမှာ ကိုယ်ပိုင်လက်ကျန်ရှိပါတယ်။',
        ),
        steps: [
          Bi(
            'Settings → Money Setup → "Manage Wallets".',
            'ဆက်တင်များ → ငွေကြေးစီစဉ်မှု → "ပိုက်ဆံအိတ်များစီမံရန်"။',
          ),
          Bi(
            'Tap + to add a wallet. Tap a wallet to rename it. Swipe it to delete it.',
            '+ နှိပ်ပြီး ပိုက်ဆံအိတ်အသစ်ထည့်ပါ။ တစ်ခုကိုနှိပ်ရင် နာမည်ပြင်ပါတယ်။ ဘေးသို့ ပွတ်ဆွဲရင် ဖျက်ပါတယ်။',
          ),
        ],
        tip: Bi(
          'Deleting a wallet moves its entries to another wallet. The last wallet cannot be deleted.',
          'ပိုက်ဆံအိတ်တစ်ခုကို ဖျက်ရင် ၎င်းရဲ့ စာရင်းတွေကို တခြားပိုက်ဆံအိတ်ထဲ ရွှေ့ပေးပါတယ်။ နောက်ဆုံးကျန်တဲ့ တစ်ခုကိုတော့ မဖျက်နိုင်ပါ။',
        ),
        tryIt: TryTarget.wallets,
      ),
      GuidePage(
        icon: 'wallet',
        title: Bi(
          'Move money between wallets',
          'ပိုက်ဆံအိတ်အချင်းချင်း ငွေလွှဲခြင်း',
        ),
        body: Bi(
          'Taking cash out of the bank is not an expense; it is the same money in another place. Use a transfer so your totals stay correct.',
          'ဘဏ်ကနေ ငွေသားထုတ်တာက ထွက်ငွေ မဟုတ်ပါဘူး၊ ပိုက်ဆံတူတူကို တခြားနေရာမှာ ထားတာပါ။ စုစုပေါင်းတွေ မှန်နေအောင် ငွေလွှဲ (transfer) ကို သုံးပါ။',
        ),
        steps: [
          Bi(
            'Open "Manage Wallets" and tap the two-arrows button at the top.',
            '"ပိုက်ဆံအိတ်များစီမံရန်" ကိုဖွင့်ပြီး ထိပ်က မြားနှစ်ချောင်း ခလုတ်ကို နှိပ်ပါ။',
          ),
          Bi(
            'Choose "From" and "To", type the amount and the date.',
            '"မှ" နဲ့ "သို့" ကို ရွေးပြီး ပမာဏနဲ့ ရက်စွဲကို ထည့်ပါ။',
          ),
          Bi(
            'Tap "Save". Two linked entries are created.',
            '"သိမ်းဆည်းပါ" ကို နှိပ်ပါ။ ချိတ်ထားတဲ့ စာရင်းနှစ်ခု ဖန်တီးပါတယ်။',
          ),
        ],
        tip: Bi(
          'Transfers are not counted as income or expense, in statistics or in the budget.',
          'ငွေလွှဲတာကို စာရင်းဇယားမှာရော ဘတ်ဂျက်မှာပါ ဝင်ငွေ/ထွက်ငွေအဖြစ် မရေတွက်ပါ။',
        ),
        tryIt: TryTarget.wallets,
      ),
      GuidePage(
        icon: 'chart',
        title: Bi(
          'See a wallet over time',
          'ပိုက်ဆံအိတ်ကို အချိန်နဲ့အမျှ ကြည့်ခြင်း',
        ),
        body: Bi(
          'On the Stats tab, the wallet chart shows the balance at the end of each of the last six months. Use the drop-down to switch wallet.',
          'စာရင်းဇယား tab မှာ ပိုက်ဆံအိတ် chart က နောက်ဆုံး ၆ လရဲ့ လကုန်လက်ကျန်ကို ပြပါတယ်။ အောက်ကျတဲ့ menu နဲ့ ပိုက်ဆံအိတ်ကို ပြောင်းပါ။',
        ),
        tryIt: TryTarget.tabStats,
      ),
    ],
  ),
  // ------------------------------------------------------------------
  GuideChapter(
    id: 'categories',
    icon: 'category',
    title: Bi('Categories', 'အမျိုးအစားများ'),
    summary: Bi('Organise your spending', 'သုံးစွဲမှုကို အမျိုးအစားခွဲခြင်း'),
    pages: [
      GuidePage(
        icon: 'category',
        title: Bi('Manage categories', 'အမျိုးအစားများ စီမံခြင်း'),
        body: Bi(
          'Categories tell you where the money goes (Food, Transport...). Expense and income have their own lists.',
          'category တွေက ပိုက်ဆံဘယ်ကိုသွားလဲ ပြပါတယ် (အစားအသောက်၊ သွားလာရေး...)။ ထွက်ငွေနဲ့ ဝင်ငွေမှာ ကိုယ်စီစာရင်းရှိပါတယ်။',
        ),
        steps: [
          Bi(
            'Settings → Money Setup → "Manage Categories".',
            'ဆက်တင်များ → ငွေကြေးစီစဉ်မှု → "အမျိုးအစားများစီမံရန်"။',
          ),
          Bi(
            'Switch between Expense and Income, tap + to add one.',
            'ထွက်ငွေ/ဝင်ငွေ ကြားပြောင်းပြီး + နှိပ်ကာ အသစ်ထည့်ပါ။',
          ),
          Bi(
            'Tap a category to rename it. All old entries follow the new name.',
            'category ကိုနှိပ်ပြီး နာမည်ပြင်ပါ။ အရင်စာရင်းအားလုံး နာမည်အသစ်ကို လိုက်ပြောင်းပါမယ်။',
          ),
          Bi(
            'Swipe a category to delete it.',
            'category ကို ဘေးသို့ပွတ်ဆွဲရင် ဖျက်ပါတယ်။',
          ),
        ],
        tip: Bi(
          'A deleted category moves its entries to "Other". "Other" itself cannot be deleted. Duplicate names are refused.',
          'ဖျက်လိုက်တဲ့ category ရဲ့ စာရင်းတွေကို "အခြား" ထဲ ရွှေ့ပေးပါတယ်။ "အခြား" ကိုယ်တိုင်ကို မဖျက်နိုင်ပါ။ နာမည်တူတာကို လက်မခံပါဘူး။',
        ),
        tryIt: TryTarget.categories,
      ),
    ],
  ),
  // ------------------------------------------------------------------
  GuideChapter(
    id: 'budget',
    icon: 'budget',
    title: Bi(
      'Budget and Safe Daily Limit',
      'ဘတ်ဂျက်နဲ့ လုံခြုံစွာသုံးနိုင်သော နေ့စဉ်ပမာဏ',
    ),
    summary: Bi('How much can I spend today?', 'ဒီနေ့ ဘယ်လောက်သုံးလို့ရလဲ'),
    pages: [
      GuidePage(
        icon: 'budget',
        title: Bi('The idea', 'အယူအဆ'),
        body: Bi(
          'The Budget tab answers one question: how much can I spend per day and still last until the end of the cycle? It takes the money available (income plus what you carried over), subtracts the savings you lock away and what you already spent, and divides the rest by the days left.',
          'ဘတ်ဂျက် tab က မေးခွန်းတစ်ခုကို ဖြေပါတယ်၊ ကာလအဆုံးထိ ကျော်လွန်မသွားဘဲ တစ်ရက်ကို ဘယ်လောက်သုံးလို့ရလဲ။ သုံးနိုင်တဲ့ငွေ (ဝင်ငွေနဲ့ ယခင်က ကျန်လာတာ) ကနေ ဖယ်ထားတဲ့ စုငွေနဲ့ သုံးပြီးတာကို နုတ်ပြီး ကျန်တာကို ကျန်ရက်ဖြင့် စားပါတယ်။',
        ),
        tip: Bi(
          'Safe daily limit = (available − locked savings − spent) ÷ days left.',
          'လုံခြုံစွာသုံးနိုင်သော နေ့စဉ်ပမာဏ = (သုံးနိုင်ငွေ − ဖယ်ထားသောစုငွေ − သုံးပြီး) ÷ ကျန်ရက်။',
        ),
        tryIt: TryTarget.tabBudget,
      ),
      GuidePage(
        icon: 'budget',
        title: Bi('Set your cycle', 'ကာလသတ်မှတ်ခြင်း'),
        body: Bi(
          'By default the cycle is the current calendar month and it moves on by itself. If your salary comes on, say, the 25th, set your own start date and length.',
          'မူလအတိုင်း ကာလက ယခုလ (ပြက္ခဒိန်လ) ဖြစ်ပြီး အလိုအလျောက် နောက်လကို ရွေ့ပါတယ်။ လစာက ၂၅ ရက်မှာ ရတယ်ဆိုရင် ကိုယ်ပိုင်စတင်ရက်နဲ့ ကာလအရှည်ကို သတ်မှတ်ပါ။',
        ),
        steps: [
          Bi('Open the Budget tab.', 'ဘတ်ဂျက် tab ကို ဖွင့်ပါ။'),
          Bi(
            'Set "Start Date" and "Cycle Length".',
            '"စတင်သည့်ရက်" နဲ့ "ကာလအရှည်" ကို သတ်မှတ်ပါ။',
          ),
        ],
        tip: Bi(
          'A start date you set stays until you change it again. Remember to move it when a new cycle begins.',
          'ကိုယ်တိုင်သတ်မှတ်တဲ့ စတင်ရက်က ထပ်မပြောင်းမချင်း ဒီအတိုင်းပဲ ရှိပါတယ်။ ကာလသစ်စတာနဲ့ ရွှေ့ဖို့ မမေ့ပါနဲ့။',
        ),
      ),
      GuidePage(
        icon: 'budget',
        title: Bi('Lock some savings', 'စုငွေ တချို့ကို ဖယ်ထားခြင်း'),
        body: Bi(
          'Locked savings are taken off the top of your income so you do not spend them by accident. Choose a percentage of this cycle\'s income, or a fixed amount.',
          'ဖယ်ထားတဲ့ စုငွေကို ဝင်ငွေထဲကနေ အရင်ဖယ်ထားတာမို့ မရည်ရွယ်ဘဲ မသုံးမိတော့ပါဘူး။ ဒီကာလဝင်ငွေရဲ့ ရာခိုင်နှုန်း သို့မဟုတ် ပုံသေပမာဏကို ရွေးနိုင်ပါတယ်။',
        ),
        steps: [
          Bi(
            'On the Budget tab open the savings setting ("Savings Goal").',
            'ဘတ်ဂျက် tab မှာ စုငွေ setting ("စုဆောင်းငွေ ရည်မှန်းချက်") ကို ဖွင့်ပါ။',
          ),
          Bi(
            'Choose "Percentage" or a fixed amount and type the value.',
            '"ရာခိုင်နှုန်း" သို့မဟုတ် ပုံသေပမာဏကို ရွေးပြီး တန်ဖိုးထည့်ပါ။',
          ),
        ],
      ),
      GuidePage(
        icon: 'info',
        title: Bi('When the limit shows zero', 'ပမာဏ သုံညပြနေရင်'),
        body: Bi(
          'The safe daily limit is zero when nothing is left to spend, or when the cycle has already ended. It never shows a broken number.',
          'သုံးစရာ မကျန်တော့ရင် သို့မဟုတ် ကာလပြီးသွားရင် နေ့စဉ်ပမာဏက သုံညပြပါတယ်။ ပျက်နေတဲ့ ကိန်းဂဏန်း ဘယ်တော့မှ မပြပါဘူး။',
        ),
        steps: [
          Bi(
            'Check "Remaining Balance" and "Days Left".',
            '"လက်ကျန်ငွေ" နဲ့ "ကျန်ရက်များ" ကို စစ်ပါ။',
          ),
          Bi(
            'If the cycle ended, move the start date to the new cycle.',
            'ကာလပြီးသွားရင် စတင်ရက်ကို ကာလသစ်သို့ ရွှေ့ပါ။',
          ),
        ],
      ),
    ],
  ),
  // ------------------------------------------------------------------
  GuideChapter(
    id: 'envelopes',
    icon: 'budget',
    title: Bi(
      'Category budgets (envelopes)',
      'အမျိုးအစားအလိုက် ဘတ်ဂျက် (စာအိတ်)',
    ),
    summary: Bi(
      'A limit per category, carry-over and alerts',
      'category တစ်ခုချင်းစီ ကန့်သတ်ငွေ၊ ကျန်ငွေလွှဲခြင်းနဲ့ သတိပေးချက်',
    ),
    pages: [
      GuidePage(
        icon: 'budget',
        title: Bi(
          'Give each category a limit',
          'category တစ်ခုချင်းစီကို ကန့်သတ်ငွေပေးပါ',
        ),
        body: Bi(
          'Think of envelopes: you put a fixed amount in the "Food" envelope for the cycle and spend only from it.',
          'စာအိတ်လို စဉ်းစားပါ။ ကာလတစ်ခုအတွက် "အစားအသောက်" စာအိတ်ထဲ ပုံသေငွေထည့်ပြီး အဲဒီထဲကပဲ သုံးတာပါ။',
        ),
        steps: [
          Bi(
            'Budget tab → "Edit" next to "Category Budgets".',
            'ဘတ်ဂျက် tab → "အမျိုးအစားအလိုက် ဘတ်ဂျက်" ဘေးက "ပြင်ရန်"။',
          ),
          Bi(
            'Tap a category and type its monthly limit. An empty value removes the limit.',
            'category ကိုနှိပ်ပြီး လစဉ်ကန့်သတ်ငွေ ထည့်ပါ။ ကွက်လပ်ထားရင် ကန့်သတ်ချက် ဖယ်ပါတယ်။',
          ),
          Bi(
            'The bar turns orange at 80% and red when the limit is used up.',
            'အတန်းက ၈၀% မှာ လိမ္မော်ရောင်၊ ကန့်သတ်ငွေ ကုန်ရင် အနီရောင် ဖြစ်ပါတယ်။',
          ),
        ],
        tryIt: TryTarget.categoryBudgets,
      ),
      GuidePage(
        icon: 'budget',
        title: Bi(
          'Carry over what you did not spend',
          'မသုံးဖြစ်တာကို နောက်ကာလသို့ လွှဲခြင်း',
        ),
        body: Bi(
          'Switch on "Carry over unused" for a category and the money left in its envelope moves into the next cycle. The row then shows "Carried over" and the available amount is limit + carried money.',
          'category တစ်ခုမှာ "မသုံးဖြစ်သည်ကို နောက်ကာလသို့ လွှဲရန်" ကို ဖွင့်ရင် စာအိတ်ထဲ ကျန်တဲ့ငွေကို နောက်ကာလထဲ ရွှေ့ပေးပါတယ်။ အတန်းမှာ "လွှဲပြောင်းလာသည်" ပြပြီး သုံးနိုင်ငွေက ကန့်သတ်ငွေ + လွှဲလာငွေ ဖြစ်ပါတယ်။',
        ),
        tip: Bi(
          'Overspending does not create a debt for the next cycle: the carry never goes below zero.',
          'လျှံသုံးမိရင် နောက်ကာလအတွက် အကြွေးမဖြစ်ပါဘူး၊ လွှဲငွေက သုံညအောက် ဘယ်တော့မှမဆင်းပါ။',
        ),
      ),
      GuidePage(
        icon: 'budget',
        title: Bi('Allocated and unallocated', 'ခွဲဝေပြီးနဲ့ မခွဲဝေရသေး'),
        body: Bi(
          'At the top of the screen you see how much you can budget, how much you already handed out to envelopes and what is left over. If you hand out more than you have, a red warning appears.',
          'စာမျက်နှာထိပ်မှာ ဘတ်ဂျက်ချနိုင်တဲ့ငွေ၊ စာအိတ်တွေအတွက် ခွဲဝေပြီးငွေနဲ့ မခွဲဝေရသေးတဲ့ငွေကို မြင်ရပါမယ်။ ရှိတာထက် ပိုခွဲဝေထားရင် အနီရောင်သတိပေးချက် ပေါ်ပါတယ်။',
        ),
      ),
      GuidePage(
        icon: 'lock',
        title: Bi('Alerts', 'သတိပေးချက်များ'),
        body: Bi(
          'When a new expense takes a category past 80% or 100% of its available amount, you get a notification, once per level.',
          'စာရင်းသစ်တစ်ခုကြောင့် category တစ်ခု သုံးနိုင်ငွေရဲ့ ၈၀% သို့မဟုတ် ၁၀၀% ကျော်သွားရင် အဆင့်တစ်ခုလျှင် တစ်ကြိမ် အကြောင်းကြားချက် ရပါမယ်။',
        ),
        tip: Bi(
          'The first time you save a limit, the phone asks for notification permission. If you refuse, alerts cannot appear; allow it in the phone settings.',
          'ကန့်သတ်ငွေ ပထမဆုံးသိမ်းတဲ့အခါ ဖုန်းက အကြောင်းကြားချက် ခွင့်ပြုချက် တောင်းပါမယ်။ ငြင်းထားရင် သတိပေးချက်မပေါ်နိုင်ပါ၊ ဖုန်း settings မှာ ခွင့်ပြုပါ။',
        ),
      ),
    ],
  ),
  // ------------------------------------------------------------------
  GuideChapter(
    id: 'recurring',
    icon: 'recurring',
    title: Bi('Recurring transactions', 'ပုံမှန်ပြန်ဖြစ်သော စာရင်းများ'),
    summary: Bi('Salary, rent, subscriptions', 'လစာ၊ အိမ်ငှားခ၊ လစဉ်ကြေး'),
    pages: [
      GuidePage(
        icon: 'recurring',
        title: Bi('Set it once', 'တစ်ကြိမ်သတ်မှတ်ရုံ'),
        body: Bi(
          'A recurring rule creates the entry for you every week or every month. Use it for your salary, rent, internet or a subscription.',
          'ပုံမှန်စာရင်းစည်းမျဉ်းက အပတ်တိုင်း သို့မဟုတ် လတိုင်း စာရင်းကို သင့်အတွက် ဖန်တီးပေးပါတယ်။ လစာ၊ အိမ်ငှားခ၊ အင်တာနက်၊ လစဉ်ကြေးတွေအတွက် သုံးပါ။',
        ),
        steps: [
          Bi(
            'Budget tab → "Recurring", tap +.',
            'ဘတ်ဂျက် tab → "ပုံမှန်စာရင်း"၊ + နှိပ်ပါ။',
          ),
          Bi(
            'Choose Expense or Income, title, amount, category and wallet.',
            'ထွက်ငွေ/ဝင်ငွေ၊ ခေါင်းစဉ်၊ ပမာဏ၊ category နဲ့ ပိုက်ဆံအိတ်ကို ရွေးပါ။',
          ),
          Bi(
            'Type how often it repeats (for example 19 and Days, or 2 and Weeks), choose the start date, then "Save".',
            'ဘယ်နှရက်/ပတ်/လ/နှစ် တစ်ကြိမ်လဲ ဂဏန်းနဲ့ ယူနစ်ကို ရွေးပါ (ဥပမာ ၁၉ နဲ့ ရက်၊ ၂ နဲ့ ပတ်)၊ စတင်ရက်ကိုရွေးပြီး "သိမ်းဆည်းပါ"။',
          ),
        ],
        tip: Bi(
          'Entries are created when you open the app, including missed periods. A rule that starts on the 31st uses the last day of shorter months.',
          'အက်ပ်ကို ဖွင့်တဲ့အခါ စာရင်းတွေ ဖန်တီးပေးပြီး လွတ်သွားတဲ့ကာလတွေကိုပါ ထည့်ပေးပါတယ်။ ၃၁ ရက်စတဲ့ စည်းမျဉ်းက လတိုတဲ့လတွေမှာ လကုန်ရက်ကို သုံးပါတယ်။',
        ),
        tryIt: TryTarget.recurring,
      ),
      GuidePage(
        icon: 'recurring',
        title: Bi('Pause, edit, delete', 'ရပ်ထားခြင်း၊ ပြင်ခြင်း၊ ဖျက်ခြင်း'),
        body: Bi(
          'Use the switch on a rule to pause it. Tap the rule to change it; a changed schedule only creates entries from today on. Swipe to delete the rule; entries already created stay.',
          'စည်းမျဉ်းပေါ်က switch နဲ့ ခဏရပ်ထားနိုင်ပါတယ်။ စည်းမျဉ်းကိုနှိပ်ပြီး ပြင်နိုင်ပါတယ်၊ ဇယားပြောင်းရင် ဒီနေ့ကစပြီးမှ စာရင်းဖန်တီးပါမယ်။ ဘေးသို့ပွတ်ဆွဲရင် စည်းမျဉ်းကိုဖျက်ပြီး ဖန်တီးပြီးသား စာရင်းတွေ ကျန်ပါတယ်။',
        ),
      ),
    ],
  ),
  // ------------------------------------------------------------------
  GuideChapter(
    id: 'debts',
    icon: 'debt',
    title: Bi('Debts', 'အကြွေးစာရင်း'),
    summary: Bi(
      'Lend, borrow, repay in parts, due dates, split a bill',
      'ချေးခြင်း၊ ပြန်ဆပ်ခြင်း၊ တစ်စိတ်တစ်ပိုင်းဆပ်ခြင်း၊ ပေးရမည့်ရက်၊ ဘီလ်ခွဲခြင်း',
    ),
    pages: [
      GuidePage(
        icon: 'debt',
        title: Bi('Add a debt', 'အကြွေးမှတ်ခြင်း'),
        body: Bi(
          'Use Debts for money that goes to or comes from another person. "Lent (They owe me)" means they owe you; "Borrowed (I owe them)" means you owe them.',
          'တခြားလူတစ်ယောက်နဲ့ ပိုက်ဆံသွား/လာတာကို အကြွေးစာရင်းမှာ မှတ်ပါ။ "ချေးပေးထားသောငွေ (ရရန်ရှိ)" ဆိုတာ သူ့ဆီက ရရန်ရှိ၊ "ချေးယူထားသောငွေ (ပေးရန်ရှိ)" ဆိုတာ သူ့ကို ပေးရန်ရှိပါတယ်။',
        ),
        steps: [
          Bi(
            'Open the Debts tab and tap +.',
            'အကြွေးစာရင်း tab ကိုဖွင့်ပြီး + နှိပ်ပါ။',
          ),
          Bi(
            'Choose "Lent (They owe me)" or "Borrowed (I owe them)", type the person\'s name (or tap a name used before).',
            '"ချေးပေးထားသောငွေ (ရရန်ရှိ)" သို့မဟုတ် "ချေးယူထားသောငွေ (ပေးရန်ရှိ)" ကိုရွေးပြီး လူနာမည်ရိုက်ပါ (သို့မဟုတ် အရင်သုံးဖူးတဲ့ နာမည်ကို နှိပ်ပါ)။',
          ),
          Bi(
            'Enter the amount, wallet and date. Optionally set a due date and a note.',
            'ပမာဏ၊ ပိုက်ဆံအိတ်၊ ရက်စွဲကို ထည့်ပါ။ ပေးရမည့်ရက်နဲ့ မှတ်ချက်ကို လိုရင်ထည့်ပါ။',
          ),
          Bi('Tap "Save".', '"သိမ်းဆည်းပါ" ကိုနှိပ်ပါ။'),
        ],
        tip: Bi(
          'Lending takes money out of the wallet right away (it is shown as an expense) and borrowing puts money in. When it is paid back, the opposite entry is made.',
          'ချေးပေးတာက ပိုက်ဆံအိတ်ထဲက ငွေကို ချက်ချင်းထုတ်ပြီး (ထွက်ငွေအဖြစ်ပြ) ချေးယူတာက ငွေဝင်ပါတယ်။ ပြန်ဆပ်တဲ့အခါ ဆန့်ကျင်ဘက်စာရင်း ဖန်တီးပါတယ်။',
        ),
        tryIt: TryTarget.tabDebts,
      ),
      GuidePage(
        icon: 'debt',
        title: Bi('Pay back in parts', 'တစ်စိတ်တစ်ပိုင်းစီ ပြန်ဆပ်ခြင်း'),
        body: Bi(
          'You do not have to settle a debt in one go. Record each payment; a progress bar shows how much is paid and how much is left.',
          'အကြွေးကို တစ်ကြိမ်တည်း ရှင်းစရာမလိုပါဘူး။ ပြန်ဆပ်တိုင်း မှတ်ပါ၊ progress bar က ပေးပြီးငွေနဲ့ ကျန်ငွေကို ပြပါတယ်။',
        ),
        steps: [
          Bi(
            'Swipe the debt to the right, or tap it and choose "Record Payment".',
            'အကြွေးကို ညာဘက်သို့ ပွတ်ဆွဲပါ၊ ဒါမှမဟုတ် နှိပ်ပြီး "ပြန်ဆပ်မှု မှတ်ရန်" ကို ရွေးပါ။',
          ),
          Bi(
            'Type the amount (25%, 50% or "Pay All" fill it for you), pick the wallet and date.',
            'ပမာဏရိုက်ပါ (၂၅%၊ ၅၀% သို့မဟုတ် "အားလုံးပေးရန်" က ဖြည့်ပေးပါတယ်)၊ ပိုက်ဆံအိတ်နဲ့ ရက်စွဲကို ရွေးပါ။',
          ),
          Bi(
            'Tap "Save". When the full amount is paid, the debt moves to "Settled" by itself.',
            '"သိမ်းဆည်းပါ" ကိုနှိပ်ပါ။ ပမာဏအပြည့်ပေးပြီးရင် အကြွေးက "ရှင်းလင်းပြီး" ထဲကို အလိုအလျောက်ရောက်ပါတယ်။',
          ),
        ],
        tip: Bi(
          'Open a debt to see its payment history. Delete a payment there if you made a mistake; the debt re-opens.',
          'အကြွေးကိုဖွင့်ရင် ပြန်ဆပ်မှုမှတ်တမ်းကို မြင်ရပါမယ်။ မှားထည့်မိရင် ဒီမှာ ဖျက်လိုက်ပါ၊ အကြွေးက ပြန်ဖွင့်ပါမယ်။',
        ),
      ),
      GuidePage(
        icon: 'lock',
        title: Bi('Due dates and reminders', 'ပေးရမည့်ရက်နဲ့ သတိပေးချက်'),
        body: Bi(
          'Give a debt a due date and a small chip shows how close it is: grey for later, orange when it is within 3 days or today, red when overdue. You also get a notification at 9:00 on the due day.',
          'အကြွေးတစ်ခုကို ပေးရမည့်ရက်ပေးထားရင် မကြာမီအနီးကပ်မှု ကို chip လေးက ပြပါတယ်၊ ကျန်သေးရင် မီးခိုးရောင်၊ ၃ ရက်အတွင်း/ယနေ့ဆို လိမ္မော်ရောင်၊ ကျော်လွန်ရင် အနီရောင်။ ပေးရမည့်နေ့ မနက် ၉ နာရီမှာလည်း အကြောင်းကြားချက် ရပါမယ်။',
        ),
        steps: [
          Bi(
            'When adding or editing a debt, tap "Due Date".',
            'အကြွေးထည့်/ပြင်ရာမှာ "ပေးရမည့်ရက်" ကိုနှိပ်ပါ။',
          ),
          Bi(
            'To remind the other person, open the debt and tap "Send Reminder". A polite message is prepared; choose the app to send it with.',
            'တစ်ဖက်လူကို သတိပေးချင်ရင် အကြွေးကိုဖွင့်ပြီး "သတိပေးစာ ပို့ရန်" ကိုနှိပ်ပါ။ ယဉ်ကျေးတဲ့စာတစ်စောင် ပြင်ပေးထားပြီး ပို့မယ့် app ကို ရွေးပါ။',
          ),
        ],
        tip: Bi(
          'Reminders need the notification permission. A debt that is settled has its reminder cancelled automatically.',
          'သတိပေးချက်တွေအတွက် အကြောင်းကြားချက်ခွင့်ပြုချက် လိုပါတယ်။ ရှင်းပြီးသား အကြွေးရဲ့ သတိပေးချက်ကို အလိုအလျောက် ပယ်ဖျက်ပါတယ်။',
        ),
      ),
      GuidePage(
        icon: 'debt',
        title: Bi('See everything by person', 'လူအလိုက် ကြည့်ခြင်း'),
        body: Bi(
          'The "By Person" view adds up all open debts with each person, so you see at a glance who owes you what.',
          '"လူအလိုက်" မြင်ကွင်းက လူတစ်ယောက်စီနဲ့ ဖွင့်ထားတဲ့ အကြွေးအားလုံးကို ပေါင်းပြပေးလို့ ဘယ်သူက ဘယ်လောက်ပေးရန်ရှိလဲ တစ်ချက်တည်းမြင်ရပါတယ်။',
        ),
        steps: [
          Bi(
            'On the Debts tab choose "By Person".',
            'အကြွေးစာရင်း tab မှာ "လူအလိုက်" ကိုရွေးပါ။',
          ),
          Bi(
            'Tap a person to see their debts. "Settle All" pays everything open with that person; "Send Reminder" prepares one message for the total.',
            'လူတစ်ယောက်ကိုနှိပ်ပြီး သူ့အကြွေးတွေကို ကြည့်ပါ။ "အားလုံးရှင်းရန်" က သူနဲ့ဖွင့်ထားတာအားလုံးကို ပေးပြီးအဖြစ်မှတ်ပါတယ်၊ "သတိပေးစာ ပို့ရန်" က စုစုပေါင်းအတွက် စာတစ်စောင် ပြင်ပေးပါတယ်။',
          ),
        ],
      ),
      GuidePage(
        icon: 'debt',
        title: Bi('Split a bill with friends', 'သူငယ်ချင်းတွေနဲ့ ဘီလ်ခွဲခြင်း'),
        body: Bi(
          'You paid for the whole dinner. Enter it once and the app records your own share as an expense and creates a debt for every friend\'s share.',
          'ညစာတစ်ခုလုံးကို သင်ပေးခဲ့တယ်။ တစ်ကြိမ်ထည့်လိုက်ရင် သင့်ဝေစုကို ထွက်ငွေအဖြစ်မှတ်ပြီး သူငယ်ချင်းတစ်ယောက်စီရဲ့ ဝေစုအတွက် အကြွေးတစ်ခုစီ ဖန်တီးပေးပါတယ်။',
        ),
        steps: [
          Bi(
            'On the Debts tab tap the two-people button at the top ("Split Bill").',
            'အကြွေးစာရင်း tab ထိပ်က လူနှစ်ယောက် ခလုတ် ("ဘီလ်ခွဲပေးရန်") ကိုနှိပ်ပါ။',
          ),
          Bi(
            'Type the bill title and the total, pick the wallet you paid from and the category.',
            'ဘီလ်အကြောင်းအရာနဲ့ စုစုပေါင်းကို ရိုက်ပြီး ပေးခဲ့တဲ့ ပိုက်ဆံအိတ်နဲ့ category ကို ရွေးပါ။',
          ),
          Bi(
            'Add your friends. "Equal" divides the total between everyone including you; "Custom" lets you type each friend\'s amount.',
            'သူငယ်ချင်းတွေကို ထည့်ပါ။ "ညီမျှစွာ" က သင်ပါ အားလုံးကို စုစုပေါင်းကို ညီညီခွဲပေးပြီး "ကိုယ်တိုင်သတ်မှတ်" က သူငယ်ချင်းတစ်ယောက်စီရဲ့ ပမာဏကို ကိုယ်တိုင်ရိုက်ခွင့်ပေးပါတယ်။',
          ),
          Bi(
            'Check "Your share" and tap "Save".',
            '"သင့်ဝေစု" ကို စစ်ပြီး "သိမ်းဆည်းပါ" ကိုနှိပ်ပါ။',
          ),
        ],
        tip: Bi(
          'Odd cents are handed out so the shares always add up exactly to the total.',
          'ပိုနေတဲ့ ဒသမကို ခွဲပေးထားလို့ ဝေစုတွေ ပေါင်းရင် စုစုပေါင်းနဲ့ အတိအကျ ကိုက်ပါတယ်။',
        ),
      ),
      GuidePage(
        icon: 'debt',
        title: Bi(
          'Settled, unsettle and delete',
          'ရှင်းလင်းပြီး၊ ပြန်ဖွင့်ခြင်းနဲ့ ဖျက်ခြင်း',
        ),
        body: Bi(
          'The "Settled" tab keeps paid-off debts. Swipe a settled debt to the right to unsettle it (its repayments are removed). Swipe left to delete a debt together with all entries it created.',
          '"ရှင်းလင်းပြီး" tab က ဆပ်ပြီးသား အကြွေးတွေကို သိမ်းထားပါတယ်။ ရှင်းပြီးသား အကြွေးကို ညာဘက်ပွတ်ဆွဲရင် ပြန်ဖွင့်ပြီး (ပြန်ဆပ်မှုတွေ ဖယ်ပါတယ်)၊ ဘယ်ဘက်ပွတ်ဆွဲရင် အကြွေးနဲ့ သူဖန်တီးခဲ့တဲ့ စာရင်းအားလုံးကို ဖျက်ပါတယ်။',
        ),
      ),
    ],
  ),
  // ------------------------------------------------------------------
  GuideChapter(
    id: 'goals',
    icon: 'goal',
    title: Bi('Savings goals', 'စုငွေရည်မှန်းချက်များ'),
    summary: Bi('Save for something specific', 'တစ်ခုခုအတွက် စုဆောင်းခြင်း'),
    pages: [
      GuidePage(
        icon: 'goal',
        title: Bi('Create a goal', 'ရည်မှန်းချက်ဖန်တီးခြင်း'),
        body: Bi(
          'A goal is something you are saving for: a phone, a trip, an emergency fund.',
          'ရည်မှန်းချက်ဆိုတာ ဖုန်း၊ ခရီး၊ အရေးပေါ်ငွေ စတဲ့ စုဆောင်းနေတဲ့အရာပါ။',
        ),
        steps: [
          Bi(
            'Budget tab → "Savings Goals", tap +.',
            'ဘတ်ဂျက် tab → "စုငွေရည်မှန်းချက်များ"၊ + နှိပ်ပါ။',
          ),
          Bi(
            'Type the name and the target amount. A deadline is optional.',
            'နာမည်နဲ့ ပန်းတိုင်ငွေကို ရိုက်ပါ။ နောက်ဆုံးသတ်မှတ်ရက်ကတော့ မထည့်လည်းရပါတယ်။',
          ),
        ],
        tryIt: TryTarget.goals,
      ),
      GuidePage(
        icon: 'goal',
        title: Bi('Add and withdraw money', 'ငွေထည့်ခြင်းနဲ့ ပြန်ထုတ်ခြင်း'),
        body: Bi(
          'Press "Add Money" whenever you put some aside, "Withdraw" if you take some back. The bar shows your progress. With a deadline, the card also tells you how much to save per month.',
          'ဘေးချထားတိုင်း "ငွေထည့်ရန်" ကိုနှိပ်ပါ၊ ပြန်ယူရင် "ပြန်ထုတ်ရန်"။ bar က တိုးတက်မှုကို ပြပါတယ်။ နောက်ဆုံးသတ်မှတ်ရက်ပါရင် တစ်လကို ဘယ်လောက်စုရမလဲဆိုတာလည်း ကဒ်ပေါ်မှာ ပြပါတယ်။',
        ),
        tip: Bi(
          'Goals are tracked separately: adding money to a goal does not change your wallet balances or your budget.',
          'ရည်မှန်းချက်တွေကို သီးခြားမှတ်ပါတယ်။ ရည်မှန်းချက်ထဲ ငွေထည့်တာက ပိုက်ဆံအိတ်လက်ကျန်ကိုပဲဖြစ်ဖြစ်၊ ဘတ်ဂျက်ကိုပဲဖြစ်ဖြစ် မပြောင်းလဲစေပါ။',
        ),
      ),
    ],
  ),
  // ------------------------------------------------------------------
  GuideChapter(
    id: 'stats',
    icon: 'chart',
    title: Bi('Statistics and insights', 'စာရင်းဇယားနဲ့ insight များ'),
    summary: Bi(
      'Charts, what the messages mean, net worth',
      'chart များ၊ သတိပေးစာတွေရဲ့ အဓိပ္ပာယ်၊ စုစုပေါင်းပိုင်ဆိုင်မှု',
    ),
    pages: [
      GuidePage(
        icon: 'chart',
        title: Bi('Choose a period', 'ကာလရွေးခြင်း'),
        body: Bi(
          'The Stats tab shows where the money went in the chosen period: "This Month", "Last 30 Days", "Budget Cycle", "All Time" or a "Custom Range". Tap a category to see its entries.',
          'စာရင်းဇယား tab က ရွေးထားတဲ့ကာလမှာ ပိုက်ဆံဘယ်ကိုသွားလဲ ပြပါတယ်၊ "ယခုလ"၊ "လွန်ခဲ့သော ရက် ၃၀"၊ "ဘတ်ဂျက်ကာလ"၊ "အချိန်အားလုံး" သို့မဟုတ် "ရက်အပိုင်းအခြားရွေးရန်"။ category တစ်ခုကိုနှိပ်ရင် သူ့စာရင်းတွေကို ကြည့်ရပါတယ်။',
        ),
        tryIt: TryTarget.tabStats,
      ),
      GuidePage(
        icon: 'tip',
        title: Bi('What the insights mean', 'insight တွေရဲ့ အဓိပ္ပာယ်'),
        body: Bi(
          'The Insights card writes short observations. Green means good news, orange means "take a look".',
          'Insights ကဒ်က ဖော်ပြချက်တိုလေးတွေ ရေးပေးပါတယ်။ အစိမ်းက သတင်းကောင်း၊ လိမ္မော်ရောင်က "ကြည့်သင့်တယ်" ဆိုလိုပါတယ်။',
        ),
        steps: [
          Bi(
            '"Your money lasts about N more days": at the current pace of spending the cycle\'s money runs out in N days.',
            '"ကျန်ငွေက ရက် N ရက်လောက်ပဲ ခံမယ်": အခုသုံးနှုန်းအတိုင်းဆိုရင် ကာလရဲ့ငွေက ရက် N ရက်မှာ ကုန်မယ်။',
          ),
          Bi(
            '"X% more than the same days last month": compares the same number of days, so early in the month it is fair.',
            '"ပြီးခဲ့တဲ့လ တူညီတဲ့ရက်တွေထက် X% ပို": ရက်အရေအတွက်တူတာကို နှိုင်းယှဉ်တာမို့ လအစပိုင်းမှာလည်း တရားမျှတပါတယ်။',
          ),
          Bi(
            '"Much higher than your usual": one recent expense is far above what you normally spend in that category.',
            '"ပုံမှန်ထက် အများကြီးပိုနေ": မကြာသေးခင်က သုံးစရိတ်တစ်ခုက အဲဒီ category ရဲ့ ပုံမှန်ထက် အလွန်များနေတယ်။',
          ),
          Bi(
            'Savings rate: the share of this month\'s income you did not spend.',
            'စုငွေနှုန်း: ဒီလဝင်ငွေထဲက မသုံးခဲ့တဲ့ အချိုး။',
          ),
        ],
      ),
      GuidePage(
        icon: 'chart',
        title: Bi(
          'Charts and net worth',
          'chart များနဲ့ စုစုပေါင်းပိုင်ဆိုင်မှု',
        ),
        body: Bi(
          'The bar chart compares income and expenses for the last six months. "Net Worth" is what you own minus what you owe: all wallets + money people owe you − money you owe.',
          'bar chart က နောက်ဆုံး ၆ လရဲ့ ဝင်ငွေနဲ့ ထွက်ငွေကို နှိုင်းယှဉ်ပြပါတယ်။ "စုစုပေါင်းပိုင်ဆိုင်မှု" ဆိုတာ ကိုယ်ပိုင်တာကနေ ကိုယ်ပေးရန်ရှိတာကို နုတ်ထားတာပါ၊ ပိုက်ဆံအိတ်အားလုံး + သူများပေးရန်ရှိတာ − ကိုယ်ပေးရန်ရှိတာ။',
        ),
      ),
    ],
  ),
  // ------------------------------------------------------------------
  GuideChapter(
    id: 'reports',
    icon: 'report',
    title: Bi('Reports', 'အစီရင်ခံစာများ'),
    summary: Bi(
      'Weekly, monthly and yearly summaries you can share',
      'မျှဝေနိုင်တဲ့ အပတ်စဉ်၊ လစဉ်၊ နှစ်စဉ် အကျဉ်းချုပ်',
    ),
    pages: [
      GuidePage(
        icon: 'report',
        title: Bi('Open a report', 'အစီရင်ခံစာဖွင့်ခြင်း'),
        body: Bi(
          'A report sums up one week, one month or one year.',
          'အစီရင်ခံစာတစ်ခုက တစ်ပတ်၊ တစ်လ သို့မဟုတ် တစ်နှစ်ကို အကျဉ်းချုပ်ပေးပါတယ်။',
        ),
        steps: [
          Bi(
            'Open it from the "Reports" card on the Stats tab.',
            'စာရင်းဇယား tab ထဲက "အစီရင်ခံစာများ" ကဒ်ကနေ ဖွင့်ပါ။',
          ),
          Bi(
            'Choose "Week", "Month" or "Year".',
            '"အပတ်"၊ "လ" သို့မဟုတ် "နှစ်" ကိုရွေးပါ။',
          ),
          Bi(
            'Use the arrows to go to earlier periods. You cannot go past the current one.',
            'မြား (arrow) တွေနဲ့ ယခင်ကာလတွေကို သွားပါ။ လက်ရှိကာလထက် ပိုမသွားနိုင်ပါ။',
          ),
        ],
        tryIt: TryTarget.reports,
      ),
      GuidePage(
        icon: 'report',
        title: Bi('How to read it', 'ဘယ်လိုဖတ်မလဲ'),
        body: Bi(
          'At the top: income, expense, net (what is left) and savings rate. The small percentage under income and expense compares with the previous period; orange means you spent more than before.',
          'ထိပ်မှာ ဝင်ငွေ၊ ထွက်ငွေ၊ အသားတင် (ကျန်တာ) နဲ့ စုငွေနှုန်း ရှိပါတယ်။ ဝင်ငွေ/ထွက်ငွေအောက်က ရာခိုင်နှုန်းအသေးလေးက ယခင်ကာလနဲ့ နှိုင်းယှဉ်တာပါ၊ လိမ္မော်ရောင်ဆိုရင် အရင်ထက် ပိုသုံးထားတာပါ။',
        ),
        steps: [
          Bi(
            'The bar chart shows each day (or each month in a yearly report).',
            'bar chart က နေ့စဉ် (နှစ်စဉ်အစီရင်ခံစာမှာ လစဉ်) ကို ပြပါတယ်။',
          ),
          Bi(
            '"Top categories" and "Biggest expenses" show what drove the total.',
            '"အများဆုံးသုံးသော အမျိုးအစားများ" နဲ့ "အကြီးဆုံးသုံးစရိတ်များ" က စုစုပေါင်းကို ဘာတွေကြောင့်ဖြစ်လဲ ပြပါတယ်။',
          ),
          Bi(
            '"Days without spending" counts the days you spent nothing.',
            '"ဘာမှမသုံးသောရက်များ" က ဘာမှမသုံးခဲ့တဲ့ရက်တွေကို ရေတွက်ပါတယ်။',
          ),
        ],
      ),
      GuidePage(
        icon: 'report',
        title: Bi('Share a report', 'အစီရင်ခံစာကို မျှဝေခြင်း'),
        body: Bi(
          'Use the top-right buttons. "Share as text" works in Burmese and is perfect for a chat message. "Share as PDF" makes a document in English.',
          'ညာထိပ်က ခလုတ်တွေကို သုံးပါ။ "စာသားအဖြစ် မျှဝေရန်" က မြန်မာလိုရပြီး chat စာတစ်စောင်အတွက် သင့်တော်ပါတယ်။ "PDF အဖြစ် မျှဝေရန်" က အင်္ဂလိပ်လို စာရွက်စာတမ်းတစ်ခု ဖန်တီးပေးပါတယ်။',
        ),
        tip: Bi(
          'Shared reports always show the real amounts, even when Privacy mode is on.',
          'မျှဝေတဲ့ အစီရင်ခံစာတွေက ကိုယ်ရေးလုံခြုံမှုမုဒ် ဖွင့်ထားလည်း ပမာဏအစစ်အမှန်ကို ပြပါတယ်။',
        ),
      ),
      GuidePage(
        icon: 'lock',
        title: Bi('Get a reminder', 'သတိပေးချက်ရယူခြင်း'),
        body: Bi(
          'Settings → "Report Reminder" sends a notification every Monday or on the 1st of each month at 10:00 so you remember to look at your report.',
          'ဆက်တင်များ → "အစီရင်ခံစာ သတိပေးချက်" က တနင်္လာနေ့တိုင်း သို့မဟုတ် လတိုင်း ၁ ရက်နေ့ မနက် ၁၀ နာရီမှာ အကြောင်းကြားပေးလို့ အစီရင်ခံစာကို ကြည့်ဖို့ မမေ့တော့ပါဘူး။',
        ),
      ),
    ],
  ),
  // ------------------------------------------------------------------
  GuideChapter(
    id: 'backup',
    icon: 'backup',
    title: Bi('Backup and restore', 'Backup နှင့် ပြန်လည်ရယူခြင်း'),
    summary: Bi(
      'Protect your data, move to a new phone, use Excel',
      'ဒေတာကာကွယ်ခြင်း၊ ဖုန်းအသစ်သို့ ရွှေ့ခြင်း၊ Excel သုံးခြင်း',
    ),
    pages: [
      GuidePage(
        icon: 'backup',
        title: Bi('Make a backup', 'Backup ထုတ်ခြင်း'),
        body: Bi(
          'Your data exists only on this phone. If the phone is lost, broken or the app is uninstalled, the data is gone. A backup is a file you keep somewhere safe.',
          'သင့်ဒေတာက ဒီဖုန်းထဲမှာပဲ ရှိပါတယ်။ ဖုန်းပျောက်၊ ပျက်ရင် သို့မဟုတ် အက်ပ်ကို uninstall လုပ်ရင် ဒေတာပျောက်ပါမယ်။ backup ဆိုတာ လုံခြုံတဲ့နေရာမှာ သိမ်းထားတဲ့ ဖိုင်တစ်ဖိုင်ပါ။',
        ),
        steps: [
          Bi(
            'Settings → "Export Backup (JSON)".',
            'ဆက်တင်များ → "အရန်ဖိုင်ထုတ်ရန် (JSON)"။',
          ),
          Bi(
            'Choose where to send the file: your email, Google Drive, a chat with yourself...',
            'ဖိုင်ကို ဘယ်ကိုပို့မလဲ ရွေးပါ၊ သင့် email၊ Google Drive၊ ကိုယ့်ကိုယ်ကိုယ် chat စသဖြင့်။',
          ),
        ],
        tip: Bi(
          'Make a backup before updating the app, changing phone, or clearing data.',
          'အက်ပ် update မလုပ်ခင်၊ ဖုန်းမပြောင်းခင်၊ ဒေတာမဖျက်ခင် backup ထုတ်ထားပါ။',
        ),
        tryIt: TryTarget.tabSettings,
      ),
      GuidePage(
        icon: 'backup',
        title: Bi('Restore a backup', 'Backup ပြန်သွင်းခြင်း'),
        body: Bi(
          'Restoring brings your data back, for example on a new phone.',
          'ပြန်သွင်းတာက ဒေတာကို ပြန်ယူတာပါ၊ ဥပမာ ဖုန်းအသစ်မှာ။',
        ),
        steps: [
          Bi(
            'Settings → "Restore Backup (JSON)" and choose the file.',
            'ဆက်တင်များ → "အရန်ဖိုင်ပြန်သွင်းရန် (JSON)" ကိုနှိပ်ပြီး ဖိုင်ကိုရွေးပါ။',
          ),
          Bi(
            '"Merge" keeps what you have and adds the new items. "Replace" deletes your current data first.',
            '"ပေါင်းထည့်ရန်" က လက်ရှိဒေတာကို ထိန်းထားပြီး အသစ်တွေကို ထည့်ပေးပါတယ်။ "အစားထိုးရန်" က လက်ရှိဒေတာကို အရင်ဖျက်ပါတယ်။',
          ),
        ],
        tip: Bi(
          'A wrong or damaged file is refused without touching your data. Receipt photos are not part of a backup.',
          'မှားနေတဲ့ ဒါမှမဟုတ် ပျက်နေတဲ့ ဖိုင်ကို သင့်ဒေတာကို မထိဘဲ ငြင်းပယ်ပါတယ်။ ပြေစာဓာတ်ပုံတွေက backup ထဲမပါပါဘူး။',
        ),
      ),
      GuidePage(
        icon: 'backup',
        title: Bi('Excel and CSV', 'Excel နဲ့ CSV'),
        body: Bi(
          '"Export Data (CSV)" makes a spreadsheet of your entries that opens in Excel (Burmese text included). "Import CSV" reads such a file.',
          '"ဒေတာထုတ်ယူရန် (CSV)" က သင့်စာရင်းတွေကို Excel မှာဖွင့်လို့ရတဲ့ ဇယားဖိုင်အဖြစ် ထုတ်ပေးပါတယ် (မြန်မာစာပါ ပါပါတယ်)။ "CSV သွင်းရန်" က ဒီလိုဖိုင်ကို ပြန်ဖတ်ပါတယ်။',
        ),
        steps: [
          Bi(
            'The columns are Date, Title, Category, Wallet, Type, Amount and an optional Note.',
            'ကော်လံတွေက Date, Title, Category, Wallet, Type, Amount နဲ့ လိုရင် Note ပါ။',
          ),
          Bi(
            'Type must be ‘Expense’ or ‘Income’. Rows that already exist are skipped, unknown categories and wallets are created.',
            'Type က ‘Expense’ သို့မဟုတ် ‘Income’ ဖြစ်ရပါမယ်။ ရှိပြီးသား အတန်းတွေကို ကျော်ပြီး မရှိသေးတဲ့ category၊ ပိုက်ဆံအိတ်တွေကို ဖန်တီးပေးပါတယ်။',
          ),
        ],
        tip: Bi(
          'Transfers are left out of the CSV because they are not income or expense.',
          'ငွေလွှဲတွေက ဝင်ငွေ/ထွက်ငွေမဟုတ်လို့ CSV ထဲ မထည့်ပါဘူး။',
        ),
      ),
    ],
  ),
  // ------------------------------------------------------------------
  GuideChapter(
    id: 'security',
    icon: 'lock',
    title: Bi('Privacy and security', 'ကိုယ်ရေးလုံခြုံမှုနဲ့ လုံခြုံရေး'),
    summary: Bi(
      'App lock, hiding amounts, screenshots, encryption',
      'အက်ပ်လော့ခ်၊ ပမာဏဖုံးခြင်း၊ screenshot၊ encrypt',
    ),
    pages: [
      GuidePage(
        icon: 'lock',
        title: Bi('Lock the app', 'အက်ပ်ကို လော့ခ်ချခြင်း'),
        body: Bi(
          'App Lock asks for your fingerprint, face or phone PIN every time the app is opened, and after you leave it for a while.',
          'အက်ပ်လော့ခ်က အက်ပ်ဖွင့်တိုင်း၊ ခဏထွက်သွားပြီးပြန်လာတိုင်း လက်ဗွေ၊ မျက်နှာ သို့မဟုတ် ဖုန်း PIN ကို တောင်းပါတယ်။',
        ),
        steps: [
          Bi(
            'Settings → switch on "App Lock" and confirm with your fingerprint or PIN.',
            'ဆက်တင်များ → "အက်ပ်လော့ခ်" ကိုဖွင့်ပြီး လက်ဗွေ/PIN နဲ့ အတည်ပြုပါ။',
          ),
          Bi(
            'Under "Auto-lock" choose how long the app may stay in the background: immediately, 30 seconds, 1, 5 or 15 minutes.',
            '"အလိုအလျောက်လော့ခ်" မှာ အက်ပ်ကို နောက်ခံမှာ ဘယ်လောက်ထားခွင့်ပေးမလဲ ရွေးပါ၊ ချက်ချင်း၊ ၃၀ စက္ကန့်၊ ၁/၅/၁၅ မိနစ်။',
          ),
        ],
        tip: Bi(
          'Your phone needs a screen lock (PIN, pattern or fingerprint) first. Turning the lock off also asks you to confirm.',
          'ဖုန်းမှာ screen lock (PIN၊ pattern သို့မဟုတ် လက်ဗွေ) အရင်ရှိရပါမယ်။ လော့ခ်ပိတ်တဲ့အခါမှာလည်း အတည်ပြုခိုင်းပါတယ်။',
        ),
      ),
      GuidePage(
        icon: 'lock',
        title: Bi(
          'Hide amounts and block screenshots',
          'ပမာဏဖုံးခြင်းနဲ့ screenshot ပိတ်ခြင်း',
        ),
        body: Bi(
          'Privacy Mode replaces every amount by dots, handy when someone is looking over your shoulder. "Block Screenshots" stops screenshots and screen recording on Android and blanks the app in the recent-apps list. On iPhone the content is covered in the app switcher.',
          'ကိုယ်ရေးလုံခြုံမှုမုဒ်က ပမာဏအားလုံးကို အစက်လေးတွေနဲ့ အစားထိုးတာမို့ လူတစ်ယောက်က နောက်ကနေ ကြည့်နေရင် အသုံးဝင်ပါတယ်။ "ဖန်သားပြင်ပုံရိုက်ခြင်း ပိတ်ရန်" က Android မှာ screenshot နဲ့ ဖန်သားပြင်မှတ်တမ်းတင်ခြင်းကို တားပြီး မကြာသေးခင် အက်ပ်စာရင်းမှာ အက်ပ်ကို အလွတ်ပြပါတယ်။ iPhone မှာတော့ app switcher ထဲမှာ အကြောင်းအရာကို ဖုံးထားပါတယ်။',
        ),
        tip: Bi(
          'The eye icon on Home switches Privacy Mode on and off quickly.',
          'အိမ်စာမျက်နှာက မျက်လုံး icon နဲ့ ကိုယ်ရေးလုံခြုံမှုမုဒ်ကို အမြန်ဖွင့်/ပိတ်နိုင်ပါတယ်။',
        ),
      ),
      GuidePage(
        icon: 'lock',
        title: Bi('Your data is encrypted', 'သင့်ဒေတာကို encrypt လုပ်ထားသည်'),
        body: Bi(
          'The database on the phone is encrypted. The key is kept in the phone\'s secure storage. That protects your data if someone copies the app\'s files, but it also means the data cannot be read after you uninstall the app.',
          'ဖုန်းထဲက database ကို encrypt လုပ်ထားပါတယ်။ key ကို ဖုန်းရဲ့ လုံခြုံတဲ့သိုလှောင်ခန်းထဲမှာ သိမ်းထားပါတယ်။ ဒါက တစ်ယောက်ယောက်က အက်ပ်ဖိုင်တွေကို ကူးယူရင်တောင် သင့်ဒေတာကို ကာကွယ်ပေးပေမယ့် အက်ပ်ကို uninstall လုပ်ပြီးရင် ဒေတာကို ဖတ်လို့မရတော့ဘူးလို့လည်း ဆိုလိုပါတယ်။',
        ),
        tip: Bi(
          'So: never uninstall the app without a backup. Keep your backup file somewhere safe.',
          'ဒါကြောင့် backup မရှိဘဲ အက်ပ်ကို uninstall မလုပ်ပါနဲ့။ backup ဖိုင်ကို လုံခြုံတဲ့နေရာမှာ သိမ်းထားပါ။',
        ),
      ),
      GuidePage(
        icon: 'lock',
        title: Bi('Notifications', 'အကြောင်းကြားချက်များ'),
        body: Bi(
          'The app can remind you about daily recording, category limits, due debts and reports. All of them need the notification permission. If you refused it, allow it in your phone\'s settings.',
          'အက်ပ်က နေ့စဉ်စာရင်းမှတ်ဖို့၊ category ကန့်သတ်ငွေ၊ ပေးရမည့်အကြွေးနဲ့ အစီရင်ခံစာတွေအတွက် သတိပေးနိုင်ပါတယ်။ အားလုံးမှာ အကြောင်းကြားချက်ခွင့်ပြုချက် လိုပါတယ်။ ငြင်းထားရင် ဖုန်း settings မှာ ခွင့်ပြုပါ။',
        ),
        steps: [
          Bi(
            'Settings → "Daily Reminder": switch it on and pick the time.',
            'ဆက်တင်များ → "နေ့စဉ် သတိပေးချက်": ဖွင့်ပြီး အချိန်ရွေးပါ။',
          ),
        ],
      ),
    ],
  ),
  // ------------------------------------------------------------------
  GuideChapter(
    id: 'faq',
    icon: 'info',
    title: Bi(
      'Tips and common questions',
      'အကြံပြုချက်များနဲ့ မေးလေ့ရှိသောမေးခွန်းများ',
    ),
    summary: Bi('Quick answers', 'အမြန်အဖြေများ'),
    pages: [
      GuidePage(
        icon: 'info',
        title: Bi('"My totals look wrong"', '"စုစုပေါင်းတွေ မှားနေသလိုပဲ"'),
        body: Bi(
          'Most surprises come from these rules:',
          'အံ့သြစရာအများစုက ဒီစည်းမျဉ်းတွေကြောင့်ပါ။',
        ),
        steps: [
          Bi(
            'Transfers between wallets are not income or expense.',
            'ပိုက်ဆံအိတ်အချင်းချင်းငွေလွှဲတာက ဝင်ငွေ/ထွက်ငွေ မဟုတ်ပါ။',
          ),
          Bi(
            'Lending money is shown as an expense until it is paid back, then an income entry is made.',
            'ချေးပေးတဲ့ငွေကို ပြန်ဆပ်သည်အထိ ထွက်ငွေအဖြစ်ပြပြီး ပြန်ဆပ်ရင် ဝင်ငွေစာရင်း ဖန်တီးပါတယ်။',
          ),
          Bi(
            'A search or filter changes the totals on Home; press "Reset" or clear the search.',
            'ရှာဖွေခြင်း/filter က အိမ်စာမျက်နှာ စုစုပေါင်းကို ပြောင်းစေပါတယ်၊ "ပြန်စရန်" နှိပ်ပါ ဒါမှမဟုတ် ရှာဖွေမှုကို ရှင်းပါ။',
          ),
          Bi(
            'The Budget tab only counts the current cycle.',
            'ဘတ်ဂျက် tab က လက်ရှိကာလကိုပဲ ရေတွက်ပါတယ်။',
          ),
        ],
      ),
      GuidePage(
        icon: 'info',
        title: Bi('More questions', 'နောက်ထပ် မေးခွန်းများ'),
        body: Bi(
          'Short answers to things people ask often.',
          'လူတွေမေးလေ့ရှိတာတွေရဲ့ အဖြေတိုများ။',
        ),
        steps: [
          Bi(
            'How do I change the language or currency? Settings.',
            'ဘာသာစကား/ငွေကြေး ဘယ်လိုပြောင်းမလဲ။ ဆက်တင်များမှာ။',
          ),
          Bi(
            'Can I type 1,500? Yes, commas and Burmese digits are understood.',
            '1,500 လို့ ရိုက်လို့ရလား။ ရပါတယ်၊ comma နဲ့ မြန်မာဂဏန်းတွေကို နားလည်ပါတယ်။',
          ),
          Bi(
            'I deleted something by mistake. Swipe-deleted entries can be undone right away from the message at the bottom.',
            'မှားဖျက်မိရင်။ ပွတ်ဆွဲဖျက်တဲ့ စာရင်းတွေကို အောက်ကစာတမ်းကနေ ချက်ချင်းပြန်ယူနိုင်ပါတယ်။',
          ),
          Bi(
            'How do I start over? Settings → "Clear All Data" deletes entries, debts and recurring rules but keeps categories and wallets. Make a backup first.',
            'အသစ်ပြန်စချင်ရင်။ ဆက်တင်များ → "ဒေတာအားလုံးဖျက်ရန်" က စာရင်း၊ အကြွေး၊ ပုံမှန်စည်းမျဉ်းတွေကို ဖျက်ပြီး category နဲ့ ပိုက်ဆံအိတ်တွေကို ထားခဲ့ပါတယ်။ အရင်ဆုံး backup ထုတ်ပါ။',
          ),
          Bi(
            'Does it work without internet? Yes, everything works offline.',
            'အင်တာနက်မရှိဘဲ အလုပ်လုပ်လား။ လုပ်ပါတယ်၊ အားလုံး offline မှာ အလုပ်လုပ်ပါတယ်။',
          ),
        ],
        tip: Bi(
          'Restart the guide any time from Settings → "User Guide".',
          'ဆက်တင်များ → "အသုံးပြုနည်းလမ်းညွှန်" ကနေ ဘယ်အချိန်မဆို လမ်းညွှန်ကို ပြန်စနိုင်ပါတယ်။',
        ),
      ),
    ],
  ),
];

GuideChapter? guideChapterById(String id) {
  for (final c in guideChapters) {
    if (c.id == id) return c;
  }
  return null;
}
