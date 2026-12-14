import 'package:integration_test/integration_test_driver.dart';

Future<void> main() => integrationDriver(
  writeResponseOnFailure: true,
  responseDataCallback: (data) async {
    await writeResponseData(
      data,
      testOutputFilename: 'control_callback_results',
    );
  },
);
