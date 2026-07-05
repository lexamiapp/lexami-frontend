import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../models/transaction.dart';
import '../models/user_profile.dart';
import '../utils/payment_config.dart';
import '../widgets/premium_upgrade_sheet.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> with WidgetsBindingObserver {
  double? _selectedPreset = 500;
  bool _isProcessing = false;
  late Razorpay _razorpay;
  final TextEditingController _customAmountController = TextEditingController();
  final FocusNode _customFocus = FocusNode();

  final List<double> _presets = [250, 500, 1000];

  double get _effectiveAmount {
    final custom = double.tryParse(_customAmountController.text.trim()) ?? 0;
    if (custom > 0) return custom;
    return _selectedPreset ?? 0;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _razorpay = Razorpay();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _handlePaymentError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);
    _customAmountController.addListener(() {
      // Deselect preset when user types a custom amount
      final text = _customAmountController.text.trim();
      if (text.isNotEmpty && _selectedPreset != null) {
        setState(() => _selectedPreset = null);
      } else if (text.isEmpty && _selectedPreset == null) {
        setState(() => _selectedPreset = 500);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _razorpay.clear();
    _customAmountController.dispose();
    _customFocus.dispose();
    super.dispose();
  }

  // Reset spinner if Razorpay sheet is dismissed via back button (no callback fired)
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _isProcessing) {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    if (mounted) setState(() => _isProcessing = false);
  }

  void _handlePaymentSuccess(PaymentSuccessResponse response) async {
    final auth = Provider.of<AuthService>(context, listen: false);
    final firestore = Provider.of<FirestoreService>(context, listen: false);
    final amount = _effectiveAmount;

    if (auth.currentUserId != null && amount > 0) {
      final transaction = AppTransaction(
        id: response.paymentId ?? DateTime.now().millisecondsSinceEpoch.toString(),
        userId: auth.currentUserId!,
        amount: amount,
        type: TransactionType.credit,
        category: TransactionCategory.wallet_recharge,
        timestamp: DateTime.now(),
        relatedId: response.paymentId,
        description: 'Wallet Recharge via Razorpay',
      );
      await firestore.processWalletTransaction(transaction);
    }
    if (mounted) setState(() => _isProcessing = false);
    _showSuccessSheet(_effectiveAmount);
  }

  void _handlePaymentError(PaymentFailureResponse response) {
    if (mounted) setState(() => _isProcessing = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Payment failed: ${response.message}')),
    );
  }

  void _handleRecharge(String userEmail) {
    final amount = _effectiveAmount;
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select or enter an amount.')),
      );
      return;
    }
    setState(() => _isProcessing = true);
    final options = {
      'key': PaymentConfig.razorpayKey,
      'amount': (amount * 100).toInt(),
      'name': PaymentConfig.businessName,
      'description': 'LexAni Wallet Recharge',
      'timeout': 300,
      'prefill': {
        'email': userEmail,
        'contact': '',
      },
      'theme': {'color': '#1E293B'},
    };
    try {
      _razorpay.open(options);
    } catch (e) {
      setState(() => _isProcessing = false);
    }
  }

  void _showSuccessSheet(double amount) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      builder: (context) => Container(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                shape: BoxShape.circle,
              ),
              child: Icon(LucideIcons.checkCircle, color: Colors.green.shade600, size: 52),
            ),
            const SizedBox(height: 20),
            Text('₹${amount.toInt()} Added!',
                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            const Text('Your wallet has been recharged successfully.',
                style: TextStyle(color: Colors.grey, fontSize: 13)),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blueGrey.shade900,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.all(16),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14))),
                child: const Text('DONE', style: TextStyle(fontWeight: FontWeight.w900)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthService>(context);
    final firestore = Provider.of<FirestoreService>(context, listen: false);
    final uid = auth.currentUserId ?? '';

    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text('My Wallet', style: TextStyle(fontWeight: FontWeight.bold)),
        elevation: 0,
      ),
      body: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: StreamBuilder<UserProfile?>(
                stream: firestore.streamUserProfile(uid),
                builder: (context, profileSnap) {
                  final profile = profileSnap.data;
                  final balance = profile?.walletBalance ?? 0.0;
                  final email = profile?.email ?? '';

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildBalanceCard(balance),
                      const SizedBox(height: 32),

                      const Text('RECHARGE WALLET',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              color: Colors.grey,
                              letterSpacing: 1)),
                      const SizedBox(height: 16),

                      // Preset amount chips
                      Row(
                        children: _presets.map((amount) {
                          final isSelected = _selectedPreset == amount;
                          return Expanded(
                            child: GestureDetector(
                              onTap: () {
                                _customAmountController.clear();
                                setState(() => _selectedPreset = amount);
                              },
                              child: Container(
                                margin: EdgeInsets.only(
                                    right: amount != _presets.last ? 10 : 0),
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? Colors.blueGrey.shade900
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isSelected
                                        ? Colors.blueGrey.shade900
                                        : Colors.grey.shade300,
                                  ),
                                  boxShadow: isSelected
                                      ? [
                                          BoxShadow(
                                              color: Colors.blueGrey
                                                  .withOpacity(0.2),
                                              blurRadius: 8)
                                        ]
                                      : null,
                                ),
                                child: Column(
                                  children: [
                                    Text(
                                      '₹${amount.toInt()}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 16,
                                        color: isSelected
                                            ? Colors.white
                                            : Colors.blueGrey.shade700,
                                      ),
                                    ),
                                    if (amount == 500)
                                      Container(
                                        margin: const EdgeInsets.only(top: 4),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? Colors.amber.shade600
                                              : Colors.amber.shade100,
                                          borderRadius:
                                              BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          'POPULAR',
                                          style: TextStyle(
                                            fontSize: 8,
                                            fontWeight: FontWeight.w900,
                                            color: isSelected
                                                ? Colors.white
                                                : Colors.amber.shade800,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),

                      const SizedBox(height: 20),

                      // Custom amount field
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _customFocus.hasFocus
                                ? Colors.blueGrey.shade700
                                : Colors.grey.shade300,
                          ),
                        ),
                        child: TextField(
                          controller: _customAmountController,
                          focusNode: _customFocus,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            hintText: 'Enter custom amount',
                            hintStyle: TextStyle(color: Colors.grey.shade400),
                            prefixText: '₹  ',
                            prefixStyle: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.blueGrey.shade700,
                                fontSize: 16),
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 14),
                          ),
                        ),
                      ),

                      const SizedBox(height: 24),

                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: (_effectiveAmount > 0 && !_isProcessing)
                              ? () => _handleRecharge(email)
                              : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blueGrey.shade900,
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: Colors.blueGrey.shade700,
                            padding: const EdgeInsets.all(16),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                          child: _isProcessing
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white),
                                )
                              : Text(
                                  _effectiveAmount > 0
                                      ? 'ADD ₹${_effectiveAmount.toInt()} TO WALLET'
                                      : 'SELECT OR ENTER AMOUNT',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.5),
                                ),
                        ),
                      ),

                      const SizedBox(height: 32),
                      _buildPlansCard(context),
                      const SizedBox(height: 32),

                      const Text('RECENT TRANSACTIONS',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              color: Colors.grey,
                              letterSpacing: 1)),
                      const SizedBox(height: 16),
                      _buildTransactionList(uid, firestore),
                    ],
                  );
                },
              ),
            ),
    );
  }

  Widget _buildBalanceCard(double balance) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.blueGrey.shade800, Colors.blueGrey.shade900],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.12), blurRadius: 12)
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.wallet, color: Colors.white54, size: 16),
              const SizedBox(width: 8),
              const Text('Available Balance',
                  style: TextStyle(color: Colors.white70, fontSize: 13)),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '₹${balance.toStringAsFixed(2)}',
            style: const TextStyle(
                color: Colors.white, fontSize: 38, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _buildPlansCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1E293B), Color(0xFF334155)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.star, color: Color(0xFFD97706), size: 16),
              const SizedBox(width: 8),
              const Text('PREMIUM PLAN',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1)),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                    color: const Color(0xFFD97706),
                    borderRadius: BorderRadius.circular(20)),
                child: const Text('₹199 / mo',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w900)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _planFeature('Unlimited AI analyses + evidence-grounded AI'),
          _planFeature('Document drafting & multi-language export'),
          _planFeature('E-Court linked alarms & notifications'),
          _planFeature('5 GB evidence vault storage'),
          _planFeature('Priority advisor matching'),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () =>
                  PremiumUpgradeSheet.show(context, trigger: PremiumTrigger.wallet),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFD97706),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                textStyle: const TextStyle(fontWeight: FontWeight.w900),
              ),
              child: const Text('See Plans & Upgrade'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _planFeature(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          const Icon(LucideIcons.check, size: 13, color: Color(0xFFD97706)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionList(String uid, FirestoreService firestore) {
    return StreamBuilder<List<AppTransaction>>(
      stream: firestore.streamUserTransactions(uid),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final transactions = snapshot.data!;
        if (transactions.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('No transactions yet.',
                  style: TextStyle(color: Colors.grey)),
            ),
          );
        }
        return ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: transactions.length,
          separatorBuilder: (context, index) =>
              Divider(color: Colors.grey.shade100),
          itemBuilder: (context, index) {
            final tx = transactions[index];
            final isCredit = tx.type == TransactionType.credit;
            final label = tx.category.name
                .replaceAll('_', ' ')
                .split(' ')
                .map((w) =>
                    w.isNotEmpty ? '${w[0].toUpperCase()}${w.substring(1)}' : '')
                .join(' ');
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: isCredit
                      ? Colors.green.withOpacity(0.08)
                      : Colors.red.withOpacity(0.08),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isCredit ? LucideIcons.arrowDownLeft : LucideIcons.arrowUpRight,
                  color: isCredit ? Colors.green.shade600 : Colors.red.shade400,
                  size: 16,
                ),
              ),
              title: Text(label,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 13)),
              subtitle: Text(
                  '${tx.timestamp.day}/${tx.timestamp.month}/${tx.timestamp.year}  '
                  '${tx.timestamp.hour.toString().padLeft(2, '0')}:${tx.timestamp.minute.toString().padLeft(2, '0')}',
                  style: const TextStyle(fontSize: 11, color: Colors.grey)),
              trailing: Text(
                '${isCredit ? "+" : "−"}₹${tx.amount.toStringAsFixed(0)}',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: isCredit ? Colors.green.shade600 : Colors.red.shade500,
                  fontSize: 15,
                ),
              ),
            );
          },
        );
      },
    );
  }
}
