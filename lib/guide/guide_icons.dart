import 'package:flutter/cupertino.dart';

/// Icon names used in the guide content -> real icons.
IconData guideIcon(String name) {
  switch (name) {
    case 'home':
      return CupertinoIcons.house_fill;
    case 'add':
      return CupertinoIcons.plus_circle_fill;
    case 'search':
      return CupertinoIcons.search;
    case 'wallet':
      return CupertinoIcons.creditcard_fill;
    case 'category':
      return CupertinoIcons.tag_fill;
    case 'budget':
      return CupertinoIcons.chart_pie_fill;
    case 'debt':
      return CupertinoIcons.person_2_fill;
    case 'goal':
      return CupertinoIcons.flag_fill;
    case 'chart':
      return CupertinoIcons.chart_bar_alt_fill;
    case 'report':
      return CupertinoIcons.doc_chart_fill;
    case 'backup':
      return CupertinoIcons.cloud_upload_fill;
    case 'lock':
      return CupertinoIcons.lock_fill;
    case 'recurring':
      return CupertinoIcons.arrow_2_circlepath;
    case 'tip':
      return CupertinoIcons.lightbulb_fill;
    default:
      return CupertinoIcons.info_circle_fill;
  }
}
