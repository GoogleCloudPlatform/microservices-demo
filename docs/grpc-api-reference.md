# gRPC API reference

The backend service contract is defined in [`protos/demo.proto`](../protos/demo.proto). All methods below are unary RPCs and use the `hipstershop` package. The fully qualified method path is `/hipstershop.<Service>/<Method>`.

For request and response field definitions, follow the linked message names in `demo.proto`.

## CartService

| Method | Request | Response | Purpose |
| --- | --- | --- | --- |
| `AddItem` | `AddItemRequest` | `Empty` | Add one item and quantity to a user's cart. |
| `GetCart` | `GetCartRequest` | `Cart` | Return the user's current cart. |
| `EmptyCart` | `EmptyCartRequest` | `Empty` | Remove all items from the user's cart. |

## RecommendationService

| Method | Request | Response | Purpose |
| --- | --- | --- | --- |
| `ListRecommendations` | `ListRecommendationsRequest` | `ListRecommendationsResponse` | Return recommended product IDs for a user and optional current product context. |

## ProductCatalogService

| Method | Request | Response | Purpose |
| --- | --- | --- | --- |
| `ListProducts` | `Empty` | `ListProductsResponse` | List all products in the catalog. |
| `GetProduct` | `GetProductRequest` | `Product` | Return one product by ID. |
| `SearchProducts` | `SearchProductsRequest` | `SearchProductsResponse` | Return products matching a text query. |

## ShippingService

| Method | Request | Response | Purpose |
| --- | --- | --- | --- |
| `GetQuote` | `GetQuoteRequest` | `GetQuoteResponse` | Calculate shipping cost for an address and items. |
| `ShipOrder` | `ShipOrderRequest` | `ShipOrderResponse` | Create a shipment and return a tracking ID. |

## CurrencyService

| Method | Request | Response | Purpose |
| --- | --- | --- | --- |
| `GetSupportedCurrencies` | `Empty` | `GetSupportedCurrenciesResponse` | List supported three-letter currency codes. |
| `Convert` | `CurrencyConversionRequest` | `Money` | Convert an amount to the requested currency. |

## PaymentService

| Method | Request | Response | Purpose |
| --- | --- | --- | --- |
| `Charge` | `ChargeRequest` | `ChargeResponse` | Charge the supplied payment method and return a transaction ID. |

## EmailService

| Method | Request | Response | Purpose |
| --- | --- | --- | --- |
| `SendOrderConfirmation` | `SendOrderConfirmationRequest` | `Empty` | Send an order confirmation to the supplied email address. |

## CheckoutService

| Method | Request | Response | Purpose |
| --- | --- | --- | --- |
| `PlaceOrder` | `PlaceOrderRequest` | `PlaceOrderResponse` | Run the checkout flow and return the completed order. |

## AdService

| Method | Request | Response | Purpose |
| --- | --- | --- | --- |
| `GetAds` | `AdRequest` | `AdResponse` | Return advertisements relevant to the supplied context keys. |

The web frontend is the external HTTP entry point for the demo; these gRPC methods describe the internal backend APIs. Deployment addresses and ports are configured by the Kubernetes or Helm manifests rather than by the protobuf contract.
