import 'package:material_ui/material_ui.dart';

import 'finance_models.dart';

class Category {
  const Category(this.id, this.type, this.en, this.sw, this.icon);
  final String id;
  final TxType type;
  final String en;
  final String sw;
  final IconData icon;

  String nameFor(String languageCode) => languageCode == 'sw' ? sw : en;
}

const expenseCategories = <Category>[
  Category('food', TxType.expense, 'Food', 'Chakula', Icons.restaurant),
  Category('transport', TxType.expense, 'Transport', 'Usafiri', Icons.directions_bus),
  Category('rent', TxType.expense, 'Rent', 'Kodi', Icons.home),
  Category('electricity', TxType.expense, 'Electricity', 'Umeme', Icons.bolt),
  Category('water', TxType.expense, 'Water', 'Maji', Icons.water_drop),
  Category('internet', TxType.expense, 'Internet', 'Intaneti', Icons.wifi),
  Category('shopping', TxType.expense, 'Shopping', 'Manunuzi', Icons.shopping_bag),
  Category('education', TxType.expense, 'Education', 'Elimu', Icons.school),
  Category('healthcare', TxType.expense, 'Healthcare', 'Afya', Icons.local_hospital),
  Category('entertainment', TxType.expense, 'Entertainment', 'Burudani', Icons.movie),
  Category('family', TxType.expense, 'Family', 'Familia', Icons.family_restroom),
  Category('business_expense', TxType.expense, 'Business', 'Biashara', Icons.store),
  Category('other_expense', TxType.expense, 'Other', 'Nyingine', Icons.more_horiz),
];

const incomeCategories = <Category>[
  Category('salary', TxType.income, 'Salary', 'Mshahara', Icons.payments),
  Category('business_income', TxType.income, 'Business', 'Biashara', Icons.store),
  Category('freelance', TxType.income, 'Freelance', 'Kazi za Kujitegemea', Icons.laptop),
  Category('investment', TxType.income, 'Investment Returns', 'Mapato ya Uwekezaji', Icons.trending_up),
  Category('gifts', TxType.income, 'Gifts', 'Zawadi', Icons.card_giftcard),
  Category('other_income', TxType.income, 'Other', 'Nyingine', Icons.more_horiz),
];

List<Category> categoriesFor(TxType type) => switch (type) {
      TxType.income => incomeCategories,
      TxType.expense => expenseCategories,
      TxType.transfer => const <Category>[],
    };

Category? categoryById(String? id) {
  if (id == null) return null;
  for (final c in [...expenseCategories, ...incomeCategories]) {
    if (c.id == id) return c;
  }
  return null;
}
