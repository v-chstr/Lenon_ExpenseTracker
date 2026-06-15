import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../models/expense_model.dart';

class ExpenseProvider with ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  List<Expense> _expenses = [];
  double _budgetLimit = 0.0;
  bool _isLoading = false;

  List<Expense> get expenses => _expenses;
  double get budgetLimit => _budgetLimit;
  bool get isLoading => _isLoading;

  double get totalExpenses {
    return _expenses.fold(0.0, (sum, item) => sum + item.amount);
  }

  double get remainingBudget {
    return _budgetLimit - totalExpenses;
  }

  String get userId => _auth.currentUser?.uid ?? '';

  ExpenseProvider() {
    _auth.authStateChanges().listen((user) {
      if (user != null) {
        fetchExpenses();
        fetchBudget();
      } else {
        _expenses.clear();
        _budgetLimit = 0.0;
        notifyListeners();
      }
    });
  }

  Future<void> fetchExpenses() async {
    if (userId.isEmpty) return;
    _isLoading = true;
    notifyListeners();

    try {
      QuerySnapshot snapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('expenses')
          .orderBy('date', descending: true)
          .get();

      _expenses = snapshot.docs.map((doc) {
        Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id; // ensure ID is correct from firestore
        return Expense.fromMap(data);
      }).toList();
    } catch (e) {
      debugPrint('Error fetching expenses: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> addExpense(Expense expense) async {
    if (userId.isEmpty) return;
    try {
      DocumentReference docRef = await _firestore
          .collection('users')
          .doc(userId)
          .collection('expenses')
          .add(expense.toMap());
      
      final newExpense = Expense(
        id: docRef.id,
        title: expense.title,
        amount: expense.amount,
        category: expense.category,
        date: expense.date,
        remarks: expense.remarks,
      );
      _expenses.insert(0, newExpense);
      notifyListeners();
    } catch (e) {
      debugPrint('Error adding expense: $e');
      rethrow;
    }
  }

  Future<void> updateExpense(Expense expense) async {
    if (userId.isEmpty) return;
    try {
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('expenses')
          .doc(expense.id)
          .update(expense.toMap());
      
      final index = _expenses.indexWhere((e) => e.id == expense.id);
      if (index != -1) {
        _expenses[index] = expense;
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Error updating expense: $e');
      rethrow;
    }
  }

  Future<void> deleteExpense(String id) async {
    if (userId.isEmpty) return;
    try {
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('expenses')
          .doc(id)
          .delete();
      
      _expenses.removeWhere((e) => e.id == id);
      notifyListeners();
    } catch (e) {
      debugPrint('Error deleting expense: $e');
      rethrow;
    }
  }

  Future<void> fetchBudget() async {
    if (userId.isEmpty) return;
    try {
      DocumentSnapshot doc = await _firestore.collection('users').doc(userId).get();
      if (doc.exists) {
        Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
        _budgetLimit = (data['budgetLimit'] ?? 0.0).toDouble();
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Error fetching budget: $e');
    }
  }

  Future<void> setBudgetLimit(double limit) async {
    if (userId.isEmpty) return;
    try {
      await _firestore.collection('users').doc(userId).set({
        'budgetLimit': limit,
      }, SetOptions(merge: true));
      _budgetLimit = limit;
      notifyListeners();
    } catch (e) {
      debugPrint('Error setting budget limit: $e');
      rethrow;
    }
  }
}
