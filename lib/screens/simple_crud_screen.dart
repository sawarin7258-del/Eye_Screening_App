import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/firestore_service.dart';
import '../services/auth_service.dart';

class SimpleCrudScreen extends StatefulWidget {
  const SimpleCrudScreen({Key? key}) : super(key: key);

  @override
  State<SimpleCrudScreen> createState() => _SimpleCrudScreenState();
}

class _SimpleCrudScreenState extends State<SimpleCrudScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final AuthService _authService = AuthService();
  
  // Controller for adding/editing
  final TextEditingController _resultController = TextEditingController();

  @override
  void dispose() {
    _resultController.dispose();
    super.dispose();
  }

  // Helper to show Add/Edit Dialog
  void _showResultDialog({String? docId, String? currentResult}) {
    // Reset or Set initial value
    _resultController.text = currentResult ?? '';
    final isEditing = docId != null;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(isEditing ? 'แก้ไขผลตรวจ' : 'เพิ่มผลตรวจ'),
          content: TextField(
            controller: _resultController,
            decoration: const InputDecoration(
              labelText: 'Result (เช่น Normal, Risk)',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('ยกเลิก'),
            ),
            ElevatedButton(
              onPressed: () async {
                final result = _resultController.text.trim();
                if (result.isEmpty) return;
                
                final user = _authService.currentUser;
                if (user == null) return;

                Navigator.pop(context); // Close dialog

                try {
                  if (isEditing) {
                    // Update
                    await _firestoreService.updateSimpleTestResult(
                      userId: user.uid,
                      docId: docId,
                      newResult: result,
                    );
                  } else {
                    // Create
                    await _firestoreService.addSimpleTestResult(
                      userId: user.uid,
                      result: result,
                    );
                  }
                  
                  if (mounted) {
                     ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(isEditing ? 'แก้ไขเรียบร้อย' : 'เพิ่มเรียบร้อย')),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Error: $e')),
                    );
                  }
                }
              },
              child: Text(isEditing ? 'บันทึก' : 'เพิ่ม'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = _authService.currentUser;

    if (user == null) {
      return const Scaffold(body: Center(child: Text('Please Login')));
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Simple CRUD (ตามโจทย์)'),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot>(
        // 3. Read Data (Real-time) sorted by createdAt descending
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('test_results')
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data?.docs ?? [];

          if (docs.isEmpty) {
            return const Center(child: Text('ไม่พบข้อมูล'));
          }

          return ListView.builder(
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final doc = docs[index];
              final data = doc.data() as Map<String, dynamic>;
              
              // 4. ListView with Result and CreatedAt
              // Handling potential missing fields safely
              final result = data['result'] as String? ?? 'No Result'; 
              
              // Handle Timestamp
              String dateStr = '-';
              if (data['createdAt'] != null && data['createdAt'] is Timestamp) {
                final date = (data['createdAt'] as Timestamp).toDate();
                dateStr = date.toString().split('.')[0]; // Simple format
              }

              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                child: ListTile(
                  title: Text(result, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(dateStr),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // 5. Update Button
                      IconButton(
                        icon: const Icon(Icons.edit, color: Colors.blue),
                        onPressed: () => _showResultDialog(
                          docId: doc.id,
                          currentResult: result,
                        ),
                      ),
                      // 5. Delete Button
                      IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () async {
                          final confirm = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('ยืนยันลบ'),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('ยกเลิก')),
                                TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ลบ', style: TextStyle(color: Colors.red))),
                              ],
                            ),
                          );

                          if (confirm == true) {
                            await _firestoreService.deleteSimpleTestResult(
                              userId: user.uid,
                              docId: doc.id,
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showResultDialog(), // Add new
        child: const Icon(Icons.add),
        backgroundColor: Colors.teal,
      ),
    );
  }
}
