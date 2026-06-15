import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';
import '../services/auth_service.dart';
import '../providers/expense_provider.dart';
import '../providers/theme_provider.dart';
import '../models/expense_model.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({Key? key}) : super(key: key);

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final currencyFormatter = NumberFormat.currency(locale: 'en_PH', symbol: '₱');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<ExpenseProvider>(context, listen: false).fetchExpenses();
      Provider.of<ExpenseProvider>(context, listen: false).fetchBudget();
    });
  }

  void _showAddExpenseDialog(BuildContext context) {
    final titleController = TextEditingController();
    final amountController = TextEditingController();
    final remarksController = TextEditingController();
    String selectedCategory = Expense.categories.first;
    DateTime selectedDate = DateTime.now();

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: const Text('Add Expense'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: titleController,
                      decoration: const InputDecoration(labelText: 'Title'),
                    ),
                    TextField(
                      controller: amountController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Amount (₱)'),
                    ),
                    DropdownButtonFormField<String>(
                      value: selectedCategory,
                      items: Expense.categories.map((category) {
                        return DropdownMenuItem(
                          value: category,
                          child: Text(category),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setStateDialog(() {
                          selectedCategory = value!;
                        });
                      },
                      decoration: const InputDecoration(labelText: 'Category'),
                    ),
                    TextField(
                      controller: remarksController,
                      decoration: const InputDecoration(labelText: 'Remarks (Optional)'),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Text('Date: ${DateFormat('MMM dd, yyyy').format(selectedDate)}'),
                        const Spacer(),
                        TextButton(
                          onPressed: () async {
                            final pickedDate = await showDatePicker(
                              context: context,
                              initialDate: selectedDate,
                              firstDate: DateTime(2000),
                              lastDate: DateTime.now(),
                            );
                            if (pickedDate != null) {
                              setStateDialog(() {
                                selectedDate = pickedDate;
                              });
                            }
                          },
                          child: const Text('Choose Date'),
                        )
                      ],
                    )
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    final title = titleController.text.trim();
                    final amount = double.tryParse(amountController.text) ?? 0.0;
                    if (title.isEmpty || amount <= 0) {
                      return; // Handle validation later
                    }

                    final newExpense = Expense(
                      id: '', // Will be set by Firestore
                      title: title,
                      amount: amount,
                      category: selectedCategory,
                      date: selectedDate,
                      remarks: remarksController.text.trim(),
                    );

                    Provider.of<ExpenseProvider>(context, listen: false)
                        .addExpense(newExpense);
                    Navigator.pop(context);
                  },
                  child: const Text('Add'),
                )
              ],
            );
          }
        );
      },
    );
  }

  void _showSetBudgetDialog(BuildContext context) {
    final budgetController = TextEditingController();
    final expenseProvider = Provider.of<ExpenseProvider>(context, listen: false);
    budgetController.text = expenseProvider.budgetLimit.toString();

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Set Daily/Monthly Budget'),
          content: TextField(
            controller: budgetController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Budget Amount (₱)'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final amount = double.tryParse(budgetController.text) ?? 0.0;
                expenseProvider.setBudgetLimit(amount);
                Navigator.pop(context);
              },
              child: const Text('Save'),
            )
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final expenseProvider = Provider.of<ExpenseProvider>(context);
    final themeProvider = Provider.of<ThemeProvider>(context);
    final authService = Provider.of<AuthService>(context, listen: false);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        actions: [
          IconButton(
            icon: Icon(themeProvider.isDarkMode ? Icons.light_mode : Icons.dark_mode),
            onPressed: () => themeProvider.toggleTheme(),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await authService.signOut();
            },
          ),
        ],
      ),
      body: expenseProvider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () => expenseProvider.fetchExpenses(),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildSummaryCard(expenseProvider, context),
                      const SizedBox(height: 24),
                      if (expenseProvider.expenses.isNotEmpty) _buildChart(expenseProvider),
                      const SizedBox(height: 24),
                      const Text(
                        'Recent Transactions',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      _buildTransactionsList(expenseProvider),
                    ],
                  ),
                ),
              ),
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddExpenseDialog(context),
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildSummaryCard(ExpenseProvider provider, BuildContext context) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            const Text(
              'Total Expenses',
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
            const SizedBox(height: 8),
            Text(
              currencyFormatter.format(provider.totalExpenses),
              style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.redAccent),
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Remaining Budget', style: TextStyle(color: Colors.grey)),
                    Text(
                      currencyFormatter.format(provider.remainingBudget),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: provider.remainingBudget >= 0 ? Colors.green : Colors.red,
                      ),
                    ),
                  ],
                ),
                TextButton.icon(
                  onPressed: () => _showSetBudgetDialog(context),
                  icon: const Icon(Icons.edit, size: 16),
                  label: const Text('Set Limit'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChart(ExpenseProvider provider) {
    // Calculate totals per category
    Map<String, double> categoryTotals = {};
    for (var expense in provider.expenses) {
      categoryTotals[expense.category] = (categoryTotals[expense.category] ?? 0) + expense.amount;
    }

    List<PieChartSectionData> sections = [];
    int colorIndex = 0;
    final colors = [Colors.blue, Colors.orange, Colors.purple, Colors.teal, Colors.red, Colors.green, Colors.yellow];

    categoryTotals.forEach((category, total) {
      if (total > 0) {
        sections.add(
          PieChartSectionData(
            value: total,
            title: '${(total / provider.totalExpenses * 100).toStringAsFixed(1)}%',
            color: colors[colorIndex % colors.length],
            radius: 50,
            titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
          ),
        );
        colorIndex++;
      }
    });

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            const Text('Expenses by Category', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 16),
            SizedBox(
              height: 200,
              child: PieChart(
                PieChartData(
                  sections: sections,
                  centerSpaceRadius: 40,
                  sectionsSpace: 2,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTransactionsList(ExpenseProvider provider) {
    if (provider.expenses.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(32.0),
        child: Center(
          child: Text('No expenses recorded yet. Tap + to add one!', textAlign: TextAlign.center),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: provider.expenses.length,
      itemBuilder: (context, index) {
        final expense = provider.expenses[index];
        return Card(
          margin: const EdgeInsets.symmetric(vertical: 4),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: Theme.of(context).colorScheme.primary.withOpacity(0.1),
              child: Icon(_getCategoryIcon(expense.category), color: Theme.of(context).colorScheme.primary),
            ),
            title: Text(expense.title, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('${expense.category} • ${DateFormat('MMM dd').format(expense.date)}'),
            trailing: Text(
              currencyFormatter.format(expense.amount),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.redAccent),
            ),
            onLongPress: () {
              // Show delete dialog
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Delete Expense'),
                  content: const Text('Are you sure you want to delete this expense?'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                    TextButton(
                      onPressed: () {
                        provider.deleteExpense(expense.id);
                        Navigator.pop(context);
                      },
                      child: const Text('Delete', style: TextStyle(color: Colors.red)),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  IconData _getCategoryIcon(String category) {
    switch (category) {
      case 'Food/Canteen':
        return Icons.fastfood;
      case 'Commute/Transportation':
        return Icons.directions_bus;
      case 'Tuition/School Fees':
        return Icons.school;
      case 'Books & Stationery':
        return Icons.book;
      case 'Boarding House/Rent':
        return Icons.house;
      case 'Entertainment/Leisure':
        return Icons.movie;
      default:
        return Icons.receipt;
    }
  }
}
