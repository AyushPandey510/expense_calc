# Expense Calculator 📱💰

A comprehensive Flutter Android application that automatically reads bank SMS messages, parses transaction details, and provides detailed spending analysis with beautiful charts and graphs.

## ✨ Features

### 🔍 **Smart SMS Reading**
- **Automatic SMS Detection**: Reads bank SMS messages from your phone
- **Intelligent Parsing**: Extracts transaction amounts, types, dates, and bank information
- **Multi-Bank Support**: Works with major Indian banks (SBI, HDFC, ICICI, AXIS, PNB, BOB, etc.)
- **Real-time Updates**: Automatically detects new SMS and processes them instantly

### 📊 **Advanced Analytics**
- **Spending Breakdown**: View total spending by bank and time period
- **Date Range Filtering**: Custom date picker with quick options (7 days, 30 days, 3 months)
- **Visual Charts**: Beautiful graphs showing spending patterns
- **Transaction History**: Complete list of all transactions with details

### 🎯 **User Experience**
- **Clean UI**: Modern Material Design 3 interface
- **Bottom Navigation**: Easy switching between Home, Transactions, and Analysis
- **Progress Indicators**: Real-time feedback during SMS processing
- **Permission Management**: Automatic SMS permission handling

### 💾 **Data Management**
- **Local Database**: SQLite storage for all transaction data
- **Offline Support**: Works without internet connection
- **Data Persistence**: All data saved locally on device
- **Batch Operations**: Efficient database operations for large datasets

## 🚀 Getting Started

### Prerequisites
- Flutter SDK (3.9.0 or higher)
- Android Studio or VS Code
- Android device or emulator (API level 21+)

### Installation

1. **Clone the repository**
   ```bash
   git clone <repository-url>
   cd expense_calc
   ```

2. **Install dependencies**
   ```bash
   flutter pub get
   ```

3. **Run the app**
   ```bash
   flutter run
   ```

### Building APK

```bash
flutter build apk --release
```

The APK will be generated at `build/app/outputs/flutter-apk/app-release.apk`

## 📱 Usage

### First Time Setup
1. **Launch the app** on your Android device
2. **Grant SMS permissions** when prompted
3. **Tap "Sync SMS Data"** to read existing bank SMS
4. **View your transactions** in the main dashboard

### Navigation
- **Home**: Overview and sync controls
- **Transactions**: Detailed list of all transactions
- **Analysis**: Spending charts and date filtering

### Features Overview
- **Automatic Processing**: Bank SMS are automatically parsed and categorized
- **Manual Entry**: Add transactions manually if needed
- **Date Filtering**: Analyze spending for specific time periods
- **Bank-wise Analysis**: See spending breakdown by bank

## 🏗️ Architecture

### Project Structure
```
lib/
├── main.dart              # App entry point with navigation
├── models/
│   └── transaction.dart   # Transaction data model
├── services/
│   ├── sms_service.dart   # SMS reading and parsing
│   └── database_service.dart # SQLite database operations
└── screens/
    ├── home_screen.dart   # Main dashboard
    ├── transactions_screen.dart # Transaction list
    └── analysis_screen.dart # Analytics and charts

android/
└── app/src/main/
    ├── AndroidManifest.xml    # Permissions and app config
    └── kotlin/com/example/expense_calc/
        ├── MainActivity.kt    # Flutter activity with SMS plugin
        └── SmsPlugin.kt       # Native SMS reading functionality
```

### Key Components

#### SMS Service (`lib/services/sms_service.dart`)
- Platform channel communication with Android
- SMS parsing with regex patterns
- Bank identification logic
- Real-time SMS listener setup

#### Database Service (`lib/services/database_service.dart`)
- SQLite database operations
- Transaction CRUD operations
- Batch insert for performance
- Date range queries for analytics

#### Android Native Code (`android/app/src/main/kotlin/`)
- **SmsPlugin.kt**: Reads SMS from Android content provider
- **MainActivity.kt**: Integrates SMS plugin with Flutter
- Optimized queries for recent SMS only (90 days)

## 🔧 Technical Details

### SMS Parsing Logic
The app uses sophisticated regex patterns to parse various bank SMS formats:

```dart
// Example patterns for different banks
RegExp amountRegex = RegExp(
  r'(?:rs\.?|inr|₹)\s*(\d+(?:,\d{3})*(?:\.\d{2})?)',
  caseSensitive: false,
);
```

### Supported SMS Formats
- **BOB**: `Rs.40.00 Dr. from A/C XXXXXX5916...`
- **SBI**: `Rs.500.00 credited to A/c ...1234`
- **HDFC**: `Debited INR 250.00 from A/c ...5678`
- **ICICI**: `Rs.1000.00 debited from account`

### Database Schema
```sql
CREATE TABLE transactions(
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  sender TEXT,
  message TEXT,
  amount REAL,
  type TEXT,        -- 'credit' or 'debit'
  date TEXT,        -- ISO 8601 format
  bank TEXT         -- Bank name
)
```

## 🔒 Permissions

The app requires the following Android permissions:

```xml
<uses-permission android:name="android.permission.READ_SMS"/>
<uses-permission android:name="android.permission.RECEIVE_SMS"/>
```

These permissions are:
- ✅ **Required**: For reading SMS messages
- ✅ **Secure**: Data stays on your device
- ✅ **Transparent**: Only bank SMS are processed

## 📈 Performance Optimizations

### SMS Reading
- **Date Filtering**: Only reads SMS from last 90 days
- **Sender Filtering**: Pre-filters messages by bank keywords
- **Batch Processing**: Efficient parsing of multiple messages

### Database Operations
- **Batch Inserts**: Multiple transactions inserted together
- **Indexed Queries**: Fast date range and bank filtering
- **Lazy Loading**: UI loads data progressively

### UI Performance
- **Efficient Lists**: Virtual scrolling for large datasets
- **Progress Indicators**: User feedback during operations
- **Optimized Builds**: Tree-shaking and minification

## 🐛 Troubleshooting

### Common Issues

**SMS Permission Not Working**
```bash
# Check if permissions are granted in Android settings
# App Settings > Permissions > SMS
```

**App Not Reading SMS**
- Ensure SMS permission is granted
- Try restarting the app
- Check if SMS contains bank transaction keywords

**Slow Performance**
- Clear app data to reset database
- Restart device if needed
- Check available storage space

### Debug Mode
```bash
flutter run --debug
```

### Release Build
```bash
flutter build apk --release --no-shrink
```

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Commit your changes
4. Push to the branch
5. Create a Pull Request

## 📄 License

This project is licensed under the MIT License - see the LICENSE file for details.

## 🙋 Support

For support and questions:
- Create an issue on GitHub
- Check the troubleshooting section
- Review the code comments for implementation details

---

**Made with ❤️ using Flutter**
