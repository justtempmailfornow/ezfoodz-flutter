import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:async';
import 'api_config.dart';
import 'auth_service.dart';
import 'restaurants_page.dart';

class OrderStatusPage extends StatefulWidget {
  final int orderId;
  final String secretCode;
  final String restaurantName;

  const OrderStatusPage({super.key, 
    required this.orderId,
    required this.secretCode,
    required this.restaurantName,
  });

  @override
  _OrderStatusPageState createState() => _OrderStatusPageState();
}

class _OrderStatusPageState extends State<OrderStatusPage> {
  List orders = [];
  Timer? pollTimer;
  bool ackLoading = false;

  @override
  void initState() {
    super.initState();
    loadOrders();
    pollTimer = Timer.periodic(const Duration(seconds: 5), (_) => loadOrders());
  }

  @override
  void dispose() {
    pollTimer?.cancel();
    super.dispose();
  }

  Future<void> loadOrders() async {
    try {
      final r = await http.get(
        Uri.parse("${ApiConfig.baseUrl}/orders/user/active"),
        headers: AuthService.authHeaders(),
      );
      if (r.statusCode == 200 && mounted) {
        setState(() => orders = jsonDecode(r.body)['orders']);
      }
    } catch (_) {}
  }

  Future<void> acknowledgeOrder(int orderId) async {
    if (ackLoading) return;
    setState(() => ackLoading = true);
    try {
      final r = await http.post(
        Uri.parse("${ApiConfig.baseUrl}/orders/$orderId/acknowledge"),
        headers: AuthService.authHeaders(),
      );
      if (!mounted) return;
      if (r.statusCode == 200) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const RestaurantsPage()),
          (_) => false,
        );
      } else {
        final err = jsonDecode(r.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err['detail'] ?? 'Could not acknowledge order')),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Network error while acknowledging order')),
      );
    } finally {
      if (mounted) {
        setState(() => ackLoading = false);
      }
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'ready': return const Color(0xFF27AE60);
      case 'given': return const Color(0xFF2980B9);
      default: return const Color(0xFFF39C12);
    }
  }

  Color _statusBgColor(String status) {
    switch (status) {
      case 'ready': return const Color(0xFFE8F8F0);
      case 'given': return const Color(0xFFEAF4FB);
      default: return const Color(0xFFFEF9EC);
    }
  }

  IconData _statusIcon(String status) {
    switch (status) {
      case 'ready': return Icons.check_circle_rounded;
      case 'given': return Icons.done_all_rounded;
      default: return Icons.restaurant_rounded;
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'ready': return '✅ Ready for pickup!';
      case 'given': return '🎉 Order completed';
      default: return '👨‍🍳 Being prepared...';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Order Status')),
      body: orders.isEmpty
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: Color(0xFFFF6B35)),
                  SizedBox(height: 16),
                  Text('Loading your orders...', style: TextStyle(color: Color(0xFF7A5C45))),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: orders.length,
              itemBuilder: (_, i) => _orderCard(orders[i]),
            ),
    );
  }

  Widget _orderCard(Map<String, dynamic> order) {
    final status = order['status'] ?? 'preparing';
    final color = _statusColor(status);
    final bgColor = _statusBgColor(status);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.12),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          // Secret code
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: color.withValues(alpha: 0.2)),
            ),
            child: Column(
              children: [
                Text(
                  order['secret_code'] ?? '',
                  style: TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.w900,
                    color: color,
                    fontFamily: 'Courier',
                    letterSpacing: 4,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Show this code at the counter',
                  style: TextStyle(color: Color(0xFF7A5C45), fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Status indicator
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(_statusIcon(status), color: color, size: 22),
                const SizedBox(width: 8),
                Text(
                  _statusLabel(status),
                  style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Progress bar
          Row(
            children: [
              _statusStep('Preparing', true, status == 'preparing', color),
              Expanded(child: Container(
                height: 3,
                decoration: BoxDecoration(
                  color: (status == 'ready' || status == 'given') ? color : const Color(0xFFFFD5B8),
                  borderRadius: BorderRadius.circular(2),
                ),
              )),
              _statusStep('Ready', status == 'ready' || status == 'given', status == 'ready', color),
              Expanded(child: Container(
                height: 3,
                decoration: BoxDecoration(
                  color: status == 'given' ? color : const Color(0xFFFFD5B8),
                  borderRadius: BorderRadius.circular(2),
                ),
              )),
              _statusStep('Given', status == 'given', status == 'given', color),
            ],
          ),
          const SizedBox(height: 20),

          // Items
          ...((order['items'] as List?) ?? []).map<Widget>((item) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${item['item_name']} × ${item['quantity']}',
                  style: const TextStyle(color: Color(0xFF7A5C45), fontSize: 14),
                ),
                Text(
                  '₹${((item['price'] as num) * (item['quantity'] as num)).toStringAsFixed(0)}',
                  style: const TextStyle(color: Color(0xFF7A5C45), fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          )),

          const Divider(color: Color(0xFFFFD5B8), height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(order['restaurant_name'] ?? '', style: const TextStyle(color: Color(0xFFB8967A), fontSize: 13)),
              Text(
                'Total: ₹${order['total']}',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Color(0xFF1C1008)),
              ),
            ],
          ),
          if (status == 'given' && order['user_acknowledged'] != true) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: ackLoading ? null : () => acknowledgeOrder(order['id'] as int),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF27AE60),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: ackLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('Order Received', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statusStep(String label, bool completed, bool active, Color color) {
    return Column(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: completed ? color : const Color(0xFFFFD5B8),
            border: active ? Border.all(color: color, width: 3) : null,
            boxShadow: completed ? [
              BoxShadow(color: color.withValues(alpha: 0.3), blurRadius: 8, spreadRadius: 1),
            ] : [],
          ),
          child: completed
              ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
              : null,
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: completed ? color : const Color(0xFFB8967A),
          ),
        ),
      ],
    );
  }
}
