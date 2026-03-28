import 'dart:async';
import 'dart:html' as html;
import 'dart:js_util' as js_util;

Future<Map<String, String>?> openRazorpayWebCheckout(
  Map<String, dynamic> options,
) async {
  final dynamic razorpayCtor = js_util.getProperty(html.window, 'Razorpay');
  if (razorpayCtor == null) {
    throw StateError('Razorpay checkout script not loaded');
  }

  final completer = Completer<Map<String, String>?>();

  final handler = js_util.allowInterop((dynamic response) {
    if (completer.isCompleted) return;
    completer.complete({
      'razorpay_order_id':
          '${js_util.getProperty(response, 'razorpay_order_id') ?? ''}',
      'payment_id': '${js_util.getProperty(response, 'razorpay_payment_id') ?? ''}',
      'signature': '${js_util.getProperty(response, 'razorpay_signature') ?? ''}',
    });
  });

  final dismiss = js_util.allowInterop(() {
    if (completer.isCompleted) return;
    completer.complete(null);
  });

  final failed = js_util.allowInterop((dynamic event) {
    if (completer.isCompleted) return;
    final dynamic errorObj = js_util.getProperty(event, 'error');
    final dynamic description =
        errorObj == null ? null : js_util.getProperty(errorObj, 'description');
    completer.completeError(
      StateError(description?.toString() ?? 'Payment failed'),
    );
  });

  final checkoutOptions = <String, dynamic>{
    ...options,
    'handler': handler,
    'modal': {
      'ondismiss': dismiss,
    },
  };

  final dynamic razorpayInstance = js_util.callConstructor(
    razorpayCtor,
    [js_util.jsify(checkoutOptions)],
  );

  js_util.callMethod(razorpayInstance, 'on', ['payment.failed', failed]);
  js_util.callMethod(razorpayInstance, 'open', []);

  return completer.future;
}
