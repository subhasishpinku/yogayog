# Yogayog Customer App — Full Functional Documentation

This document describes the current customer application implementation based on the Flutter source code under `lib/`. It is an as-is functional and technical document. Where the backend API contract is not available, fields are documented from the screens, services and models currently present in the project.

## 1. Application overview

Yogayog is a courier and logistics customer application. A customer can authenticate using mobile OTP, create a customer account, book local/national/international shipments, calculate rates, select a courier or vehicle, pay through wallet or BillDesk, track shipments, download invoices, upload KYC/shipment documents, raise claims and contact support.

## 2. Main customer journey

```text
Splash
  ├─ Auth token found → Dashboard
  └─ No token → Login

Login → Mobile OTP → New user registration → Email OTP → Dashboard

Dashboard → Select service
  ├─ Local Bike
  ├─ Local Truck
  ├─ National / Domestic
  ├─ National Import / Export
  └─ International Import / Export

Service → Pickup/Drop → Package → PIN/serviceability → Rate → Courier/vehicle
        → Confirm order → Wallet/BillDesk payment → Booking success → Tracking
```

## 3. Application-level logic

### Startup and global guards

- `main.dart` loads `auth_token` from `SharedPreferences` and applies it as a Bearer token to the Dio client.
- Notification permission is requested and local notifications are initialized.
- All feature providers are registered through `MultiProvider` and `ChangeNotifierProvider`.
- If internet is unavailable, `NoInternetScreen` replaces the application child.
- If GPS is disabled, `GpsOffScreen` replaces the application child.
- API base URL: `https://courier.yogayog.net/api/`.
- Dio connect and receive timeouts are both 20 seconds.
- Most services consider a response valid when `success == true`; API or network messages are shown to the user on failure.

### Authentication flow

1. The user enters a 10-digit mobile number.
2. The app calls `auth/send-otp` with `login_as` and `mobile`.
3. The user enters the OTP and the app calls `auth/verify-otp` with `login_as`, `mobile` and `otp`.
4. Existing users go to Dashboard. New users go to the registration screen.
5. Registration requires email OTP verification and terms acceptance.
6. On successful login or registration, the returned token is saved and Dashboard is opened.
7. Logout uses the `logout` endpoint after a confirmation dialog.

### Registration fields

| UI field | API key | Current logic |
|---|---|---|
| Name | `name` | Required |
| Email | `email` | Required; email OTP is sent from this value |
| Mobile | `mobile` | Comes from the mobile login flow |
| Account type | `client_type` | Selected in the UI and sent lowercase |
| Payment mode | `payment_mode` | Selected in the UI and sent lowercase |
| Markup type | `markup_type` | Required by the service method; the UI flow does not consistently expose/populate it and should be verified |
| Address | `address` | Required |
| City | `city` | Can be auto-filled from PIN lookup |
| State | `state` | Can be auto-filled from PIN lookup |
| Pincode | `pincode` | Six-digit Indian PIN |
| Terms accepted | Client-side only | Must be accepted before registration |

Email verification uses:

- `mail/send-otp`: `email`, `name`
- `mail/verify-otp`: `email`, `otp`

## 4. Dashboard and home sections

- **Profile:** Loaded from `profile`. The model includes name, email, mobile, payment mode, account type, address, city, PIN and state.
- **Service catalogue:** Loaded from `static-services`. Each service can include `service_id`, `name`, `description`, `icon` and `price`.
- **Home banners:** Loaded from `home-screen-middle-banners`. Multiple backend image keys are supported, including `image_url`, `banner_image`, `banner_url`, `file_url`, `path`, `image` and `url`.
- **Quick tracking:** The user enters an AWB/order number and the app sends `tracking_number` to `track-order`.
- **More/menu area:** Provides access to profile, wallet, history, invoices, saved addresses, hubs/branches, contacts, cutoff times, terms/privacy, help/support and claims/refunds.

### Quick tracking response fields

- `order_id`
- `customer_name`
- `weight`
- `value`
- `status`
- `last_updated`
- `timeline[]`: `status`, `created_at`, `updated_at`

## 5. Common booking data model

Most booking flows use pickup and drop location objects.

### Pickup and drop fields

- Contact name: `name`
- Contact phone: `mobile`, `phone` or `phone_number`
- Full address: `address` or `street`
- House number: `house_no`, `house_number` or `house_numb`
- City: `city`
- State: `state`
- Country: `country`, `country_name`, `country_code` or `country_cde`
- PIN: `pincode` or `pin`
- Latitude: `lat`
- Longitude: `lng` or `lon`
- Saved-location metadata: `id`, `flag`

### Package fields

- Package type/category
- Package description or delivery instruction
- Quantity/number of packages
- Weight or approximate weight
- Length, breadth and height in centimetres
- Shipment value where required by the selected service

## 6. Local Bike booking

Related code: `bikescreen/`

### Flow

1. Search or select pickup and drop locations.
2. Reuse a saved location or save a new pickup/drop address.
3. Check pickup and delivery PIN serviceability.
4. Enter package information, weight and dimensions where applicable.
5. Request rates.
6. Select a vehicle/rate.
7. Review and confirm the order.
8. Select wallet or online payment.
9. Open booking success and invoice actions.

### Rate request fields

```json
{
  "service_id": 0,
  "sub_service_id": 0,
  "package_type_id": 0,
  "weight": 0.0,
  "pickup_lat": 0.0,
  "pickup_lng": 0.0,
  "drop_lat": 0.0,
  "drop_lng": 0.0,
  "pickup_pincode": "000000",
  "delivery_pincode": "000000"
}
```

### Rate response

- Service type
- Distance
- Vehicle/rate list
- Vehicle type
- Base price
- Final price
- Price breakdown: base price, other charges, markup, GST, CGST, SGST, discount and final price

The confirmation flow blocks payment when required drop name or phone number is missing.

## 7. Local Truck booking

Related code: `truckscreen/`

- Uses the same general address, saved-location, PIN and contact flow as Local Bike.
- Includes a truck/vehicle selection screen.
- Weight and package dimensions are important inputs.
- Rates are requested through `rates` using the truck rate model.
- The confirmation screen includes delivery instructions/notes.
- Drop name, phone and house number are validated before payment.

## 8. National/domestic booking

Related code: `nationaldetails/`, `choosecourier/`, `confirmorder/` and `Payment/`.

### Fields

- Pickup PIN, house number, city and state
- Pickup name and phone
- Drop PIN, house number, city and state
- Drop name and phone
- Package type and quantity
- Length, breadth and height in centimetres
- Weight/approximate weight
- Shipment value where required
- Delivery instruction/notes where applicable

### Logic

- Pickup and drop serviceability is checked.
- A non-serviceable area shows a service-unavailable message and blocks the next step.
- Rates are calculated and courier options can be selected.
- Prepaid order creation uses `order/create`.
- Postpaid flow uses `order/create-postpaid`.
- National import and export have separate service, confirmation and payment screens.

## 9. International import/export booking

Related code: `internationalimport/` and `internationaldetails/`.

### Additional fields

- Country
- State
- City
- Full address
- PIN/postal code
- House number
- Contact name
- Contact phone
- Package dimensions, quantity and weight

### Logic

- User selects international pickup and drop locations.
- Courier/rate options are loaded through `rates`.
- Postpaid orders use `order/create-postpaid`.
- International tracking provides map/route presentation.
- Google Directions API is used when pickup and drop coordinates are available; a visual fallback route is used when a route cannot be returned.

## 10. Courier and vehicle selection

The `choosecourier/` and bike/truck selection screens present available service options after rate calculation.

Typical displayed data includes:

- Courier/vehicle name
- Service/sub-service name
- Distance or estimated route
- Base rate
- Additional charges
- GST and other taxes
- Markup/discount
- Final payable amount
- Edit action to return to shipment details

## 11. Payment and order completion

### Payment options

#### Wallet

The app calls `customer-wallet-pay?amount=<amount>` to debit the wallet for an order or add-money flow. Invalid amounts and payment errors are displayed in the UI.

#### BillDesk/online payment

1. Create or initialize the order through `order/create`.
2. Initialize BillDesk through `payment/create`.
3. Parse gateway information from `gatewayResponse`.
4. Open the BillDesk SDK/webview flow.
5. Handle success, cancellation and failure.

The BillDesk response parser expects:

- `orderId` or gateway `orderid`
- Gateway `mercid`
- Redirect link parameter `bdorderid`
- Redirect header `authorization`

The UI prevents processing when no payment method is selected and shows a cancellation message when the gateway is closed or cancelled.

### Order response fields

- `order_id` or `id`
- `invoice_id`
- `invoice_url`
- Numeric database `id`, required by invoice download

### Booking success

- Shows booking/order summary.
- Downloads the invoice from the returned invoice URL when available.
- Otherwise uses `orders/{id}/invoice/download`.
- Provides a Back to Home action.

## 12. Tracking and shipment status

### Tracking features

- Quick tracking from Dashboard.
- All-orders tracking screen with search by AWB, city or receiver.
- Status-specific presentation for local bike, local truck, national and international orders.
- Timeline/status display.
- Map route display when coordinates are available.
- Rider call action when a rider phone number is available.
- Google Maps direction action when pickup and drop addresses are available.

### Tracking-related status views

- Local bike: out for delivery
- Local truck: out for delivery
- National: in transit/out for delivery
- International export: international route/status view

## 13. History and shipment management

### History API

`bookings` is called as a POST request with optional query parameters:

- `service_id`
- `sub_service_id`

### Booking fields

- `id`
- `order_id`
- `order_no`
- `service_id`
- `sub_service_id`
- `order_date`
- `service_name`
- `sub_service_name`
- `amount`
- `status`
- `payment_done`
- `payment_mode`
- Pickup city, name, address and mobile
- Drop city, name, address and mobile
- Rider name and mobile

The response is split into `upcoming_orders` and `past_orders`. A booking is considered delivered when its status contains the word `deliver`.

### Shipment/order actions

- View order details
- Search order history
- Modify booking
- Reschedule pickup
- Cancel-order confirmation UI

The current endpoint inventory does not contain a dedicated cancellation endpoint, so the cancellation action should be verified against the backend contract.

## 14. Pickup rescheduling

### Fields

- `order_id`
- `pickup_date` in `YYYY-MM-DD` format
- `pickup_time`

### Current time slots

- `18:30`
- `19:00`
- `19:30`
- `20:00`

The screen provides date selection, time selection, a review dialog and final confirmation. The request is sent to `order/reschedule-pickup`.

## 15. Wallet and ledger

- Add Money screen accepts an amount.
- Invalid or empty amount blocks payment.
- Wallet payment uses the payment gateway flow.
- Wallet balance/summary and ledger are available from the wallet section.
- Ledger endpoint: `customer-wallet-ledger`.
- Transaction records are displayed through the wallet ledger model and may include amount, transaction type, status, date, reference and message depending on backend response.

## 16. KYC and paperwork

Related code: `paperworkrequired/`.

### Supported documents

- PAN
- Aadhaar
- Voter ID

### KYC flow

1. Load document status from `kyc/documents`.
2. Enter the selected document number.
3. Verify the document:
   - PAN: `kyc/verify-pan` with `pan`
   - Aadhaar: `kyc/verify-aadhar` with `aadhaar`
   - Voter ID: `kyc/verify-voter` with `voter_no`
4. Read the returned `full_name` when verification succeeds.
5. Upload the document image as multipart form data.

### KYC upload fields

- `document_type`
- `number`
- `file`

### KYC document response fields

- `type`
- `label`
- `number`
- `uploaded`
- `download_url`

## 17. Shipment document upload

Related code: `shipmentdocument/`.

- The user uploads documents against an existing order.
- Multipart fields:
  - `order_id`
  - `document_type`
  - `file`
- The UI provides a document checklist and Upload/Verify & Upload actions.
- Endpoint: `upload-document`.

## 18. Claims, disputes and refunds

Related code: `disputes/` and `claimsrefund/`.

### Claim submission fields

- `order_id`
- `issue`
- `description`
- `photos[]`: one or more images
- `video`: optional video

Claims are submitted as multipart form data to `order/send-issue`.

### Claim list

The app loads existing claims from `order/get-issues`. Claim cards can display claim status/details and actions such as View Claim Details and Contact Support.

## 19. Addresses and location services

### Saved addresses

- Load: `locations?service_id=<serviceId>`
- Save pickup: `locations/pickup`
- Save drop: `locations/drop`

Saved address model fields:

- `id`
- `name`
- `mobile`/phone
- House number
- Address/street
- City
- PIN
- State
- Country
- Latitude
- Longitude
- Flag

### Location search and PIN lookup

- Google Places/Geocoding is used for address suggestions.
- A six-digit PIN can automatically populate city and state where Google returns the information.
- PIN serviceability endpoint: `check/pincode-serviceability?pincode=<pincode>`.

### Nearby branches and hubs

- Endpoint: `nearby-branches?city=<city>&state_code=<stateCode>`.
- Branch/hub cards may show name, address, phone, type and directions action.

## 20. Support and information sections

- **Help & Support:** FAQs and contact actions.
- **Contact Persons:** Loads `contacts` and displays grouped contact cards with phone/action buttons.
- **Cut-off Time:** Loads all cutoff times or a service-specific cutoff from `cutoff-times` and `cutoff-times/{serviceId}`.
- **Terms & Privacy:** Loads `terms-and-conditions` and displays document, section and content data.
- **Invoices:** Loads `orders/invoices`, lists invoices and downloads invoice PDFs.
- **Profile:** Profile display and edit UI. Some verification/save actions are currently placeholders.

## 21. Complete API endpoint inventory

| Method | Endpoint | Purpose |
|---|---|---|
| POST | `auth/send-otp` | Send mobile OTP |
| POST | `auth/verify-otp` | Verify mobile OTP |
| POST | `auth/register-customer` | Create customer account |
| POST | `mail/send-otp` | Send email OTP |
| POST | `mail/verify-otp` | Verify email OTP |
| POST | `logout` | Logout |
| GET | `profile` | Load profile |
| GET | `static-services` | Load service catalogue |
| GET | `home-screen-middle-banners` | Load home banners |
| POST | `track-order` | Track by AWB/order number |
| GET | `customer-wallet-ledger` | Load wallet ledger |
| POST | `customer-wallet-pay` | Wallet debit/payment |
| POST | `bookings` | Load booking history |
| GET | `locations` | Load saved locations |
| POST | `locations/pickup` | Save pickup location |
| POST | `locations/drop` | Save drop location |
| POST | `rates` | Calculate courier/vehicle rates |
| POST | `order/create` | Create prepaid order |
| POST | `order/create-postpaid` | Create postpaid order |
| POST | `payment/create` | Initialize BillDesk payment |
| GET | `nearby-branches` | Load branches/hubs |
| GET | `cutoff-times` | Load all cutoff times |
| GET | `cutoff-times/{serviceId}` | Load service cutoff time |
| GET | `contacts` | Load contact persons |
| GET | `check/pincode-serviceability` | Check PIN serviceability |
| GET | `terms-and-conditions` | Load terms/privacy |
| GET | `orders/invoices` | Load invoice list |
| GET | `orders/{id}/invoice/download` | Download invoice PDF |
| GET | `kyc/documents` | Load KYC document status |
| POST | `kyc/verify-pan` | Verify PAN |
| POST | `kyc/verify-aadhar` | Verify Aadhaar |
| POST | `kyc/verify-voter` | Verify Voter ID |
| POST | `kyc/documents` | Upload KYC document |
| POST | `upload-document` | Upload shipment document |
| GET | `order/get-issues` | Load claims |
| POST | `order/send-issue` | Submit claim |
| POST | `order/reschedule-pickup` | Reschedule pickup |

## 22. State management and project structure

- State management: Provider and `ChangeNotifier`.
- API client: `lib/core/network/api_client.dart`.
- Endpoint constants: `lib/core/network/api_endpoints.dart`.
- Network/service layer: `lib/core/services/`.
- Feature screens are grouped into folders such as login, OTP, home, booking, payment, history, tracking, wallet, KYC, support and disputes.
- BillDesk SDK is included under the project’s `billDeskSDK/` directory.

## 23. Current implementation gaps and risks

1. `markup_type` is required by the registration service method but is not consistently populated by the registration UI. This may cause backend validation failure.
2. Some tracking screens contain demo/fallback presentation logic. All tracking screens should be verified against real API data.
3. A Google Maps/Places API key is present as a source-code default. It should be rotated, restricted by platform, and preferably supplied through secure build configuration or a backend proxy.
4. Dio request/response data is printed to logs. Release builds should not log tokens, personal data or payment data.
5. `validateStatus` accepts every status below 500. Error handling should be standardized across all services.
6. The UI contains a cancel-order confirmation, but no clear cancellation endpoint exists in the endpoint inventory.
7. Some profile save and verification actions appear to be placeholders; a profile update endpoint is not present in the current endpoint list.
8. Wallet debit, order creation and payment callback flows need idempotency and duplicate-submit protection.
9. Logout should clear token, cookie and cached profile data together.
10. File uploads should validate MIME type, file size, file extension, image/video type and upload progress.
11. Google API and BillDesk credentials must not be committed as production secrets.

## 24. Recommended QA checklist

- New user: mobile OTP → email OTP → registration → dashboard
- Existing user: mobile OTP → dashboard
- Invalid, expired and resent OTP
- Invalid email OTP and duplicate email verification
- No internet and GPS-off states
- Create and reuse saved pickup/drop addresses
- Invalid, serviceable and non-serviceable PINs
- Local Bike, Local Truck, National and International rate calculation
- Missing receiver name, phone and house-number validation
- Wallet payment with insufficient balance and successful balance
- BillDesk success, cancellation, timeout, retry and duplicate taps
- Booking success and invoice download
- Upcoming/past history, search and order details
- Tracking invalid AWB, active order, delivered order and route unavailable states
- Reschedule date/time and API failure
- PAN/Aadhaar/Voter verification and invalid documents
- Shipment document upload
- Claim submission with images and optional video
- Logout, back navigation and token invalidation
- File size/type validation and upload failure recovery

## 25. Customer-facing section list

1. Login
2. Mobile OTP
3. New customer registration
4. Email OTP verification
5. Home/Dashboard
6. Book Shipment
7. Local Bike
8. Local Truck
9. National/Domestic Courier
10. National Import
11. National Export
12. International Import
13. International Export
14. Choose Courier/Vehicle
15. Pickup and Drop Address
16. Package Details
17. Rate Calculation
18. Order Confirmation
19. Wallet
20. Add Money
21. BillDesk Payment
22. Booking Success
23. Invoice Download
24. Track Order
25. All Orders
26. History/My Shipments
27. Reschedule Pickup
28. Saved Addresses
29. Nearby Hubs/Branches
30. Contact Persons
31. Cut-off Time
32. KYC/Paperwork
33. Shipment Documents
34. Claims/Disputes/Refund
35. Invoices
36. Profile/Edit Profile
37. Help & Support
38. Terms & Privacy
39. Logout

