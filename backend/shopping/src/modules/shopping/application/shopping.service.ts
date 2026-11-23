import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { In, IsNull, Repository } from 'typeorm';
import {
  AddressType,
  AuditAction,
  CartStatus,
  FulfillmentType,
  OrderStatus,
  PaymentMethod,
  PaymentStatus,
} from '../domain/shopping.enums.js';
import { BuyerAddressEntity } from '../infrastructure/entities/buyer-address.entity.js';
import { CartEntity } from '../infrastructure/entities/cart.entity.js';
import { CartItemEntity } from '../infrastructure/entities/cart-item.entity.js';
import { OrderEntity } from '../infrastructure/entities/order.entity.js';
import { OrderItemEntity } from '../infrastructure/entities/order-item.entity.js';
import { OrderPaymentEntity } from '../infrastructure/entities/order-payment.entity.js';
import { OrderStatusHistoryEntity } from '../infrastructure/entities/order-status-history.entity.js';
import { AuditLogEntity } from '../infrastructure/entities/audit-log.entity.js';

// ── Actor context (from gateway headers) ──────────────────────────────────
interface ActorContext {
  actorProfileId: number | null;
  actorUserId: number | null;
  requestId: string | null;
}

// ── Address inputs ────────────────────────────────────────────────────────
export interface CreateAddressInput extends ActorContext {
  userId: number;
  label: string;
  addressType: AddressType;
  contactName: string;
  phone?: string | null;
  country: string;
  state?: string | null;
  city?: string | null;
  zone?: string | null;
  addressLine1: string;
  addressLine2?: string | null;
  reference?: string | null;
  latitude?: number | null;
  longitude?: number | null;
  isDefault?: boolean;
}

export interface UpdateAddressInput extends ActorContext {
  addressId: number;
  userId: number;
  label?: string;
  addressType?: AddressType;
  contactName?: string;
  phone?: string | null;
  country?: string;
  state?: string | null;
  city?: string | null;
  zone?: string | null;
  addressLine1?: string;
  addressLine2?: string | null;
  reference?: string | null;
  latitude?: number | null;
  longitude?: number | null;
  isDefault?: boolean;
}

// ── Cart inputs ───────────────────────────────────────────────────────────
export interface AddToCartInput extends ActorContext {
  userId: number;
  storeId: number;
  productId: number;
  quantity: number;
  unitPrice: number;
  productSnapshot?: Record<string, unknown> | null;
}

// ── Checkout inputs ───────────────────────────────────────────────────────
export interface CheckoutInput extends ActorContext {
  userId: number;
  cartId: number;
  addressId?: number | null;
  fulfillmentType: FulfillmentType;
  paymentMethod: PaymentMethod;
  deliveryFee?: number;
  notes?: string | null;
}

// ── Payment inputs ────────────────────────────────────────────────────────
export interface RegisterPaymentInput extends ActorContext {
  orderId: number;
  paymentMethod: PaymentMethod;
  amount: number;
  transactionReference?: string | null;
  paymentProofUrl?: string | null;
  gatewayName?: string | null;
  gatewayTransactionId?: string | null;
  gatewayResponse?: Record<string, unknown> | null;
}

// ── Order status input ────────────────────────────────────────────────────
export interface AdvanceOrderStatusInput extends ActorContext {
  orderId: number;
  newStatus: OrderStatus;
  comment?: string | null;
}

// ── Audit log filters ─────────────────────────────────────────────────────
export interface AuditLogFilters {
  entityName?: string;
  entityId?: number;
  action?: AuditAction;
  actorProfileId?: number;
  limit?: number;
}

@Injectable()
export class ShoppingService {
  constructor(
    @InjectRepository(BuyerAddressEntity, 'shopping')
    private readonly addressRepository: Repository<BuyerAddressEntity>,

    @InjectRepository(CartEntity, 'shopping')
    private readonly cartRepository: Repository<CartEntity>,

    @InjectRepository(CartItemEntity, 'shopping')
    private readonly cartItemRepository: Repository<CartItemEntity>,

    @InjectRepository(OrderEntity, 'shopping')
    private readonly orderRepository: Repository<OrderEntity>,

    @InjectRepository(OrderItemEntity, 'shopping')
    private readonly orderItemRepository: Repository<OrderItemEntity>,

    @InjectRepository(OrderPaymentEntity, 'shopping')
    private readonly orderPaymentRepository: Repository<OrderPaymentEntity>,

    @InjectRepository(OrderStatusHistoryEntity, 'shopping')
    private readonly orderStatusHistoryRepository: Repository<OrderStatusHistoryEntity>,

    @InjectRepository(AuditLogEntity, 'shopping')
    private readonly auditLogRepository: Repository<AuditLogEntity>,
  ) {}

  // ═══════════════════════════════════════════════════════════════════════
  //  ADDRESSES
  // ═══════════════════════════════════════════════════════════════════════

  async listAddresses(userId: number) {
    return this.addressRepository.find({
      where: { userId: String(userId), deletedAt: IsNull() },
      order: { isDefault: 'DESC', createdAt: 'DESC' },
    });
  }

  async getAddress(id: number) {
    const address = await this.addressRepository.findOne({
      where: { id: String(id), deletedAt: IsNull() },
    });
    if (!address) {
      throw new NotFoundException(`Address ${id} not found`);
    }
    return address;
  }

  async createAddress(input: CreateAddressInput) {
    this.validateAddressInput(input);

    // If this address is default, clear other defaults
    if (input.isDefault) {
      await this.clearDefaultAddresses(input.userId);
    }

    const entity = this.addressRepository.create({
      userId: String(input.userId),
      label: input.label.trim(),
      addressType: input.addressType,
      contactName: input.contactName.trim(),
      phone: input.phone ?? null,
      country: input.country.trim(),
      state: input.state ?? null,
      city: input.city ?? null,
      zone: input.zone ?? null,
      addressLine1: input.addressLine1.trim(),
      addressLine2: input.addressLine2 ?? null,
      reference: input.reference ?? null,
      latitude: input.latitude !== null && input.latitude !== undefined
        ? String(input.latitude) : null,
      longitude: input.longitude !== null && input.longitude !== undefined
        ? String(input.longitude) : null,
      isDefault: input.isDefault ?? false,
      isActive: true,
      createdBy: input.actorUserId !== null ? String(input.actorUserId) : null,
      updatedBy: input.actorUserId !== null ? String(input.actorUserId) : null,
    });

    const saved = await this.addressRepository.save(entity);

    await this.insertAuditLog({
      entityName: 'buyer_addresses',
      entityId: Number(saved.id),
      action: AuditAction.INSERT,
      actorProfileId: input.actorProfileId,
      requestId: input.requestId,
      changes: { label: input.label, addressType: input.addressType },
    });

    return saved;
  }

  async updateAddress(input: UpdateAddressInput) {
    const address = await this.getAddress(input.addressId);

    if (address.userId !== String(input.userId)) {
      throw new BadRequestException('Address does not belong to user');
    }

    // If setting as default, clear other defaults
    if (input.isDefault === true) {
      await this.clearDefaultAddresses(input.userId);
    }

    const changes: Record<string, unknown> = {};

    if (input.label !== undefined) { address.label = input.label.trim(); changes.label = input.label; }
    if (input.addressType !== undefined) { address.addressType = input.addressType; changes.addressType = input.addressType; }
    if (input.contactName !== undefined) { address.contactName = input.contactName.trim(); changes.contactName = input.contactName; }
    if (input.phone !== undefined) { address.phone = input.phone; changes.phone = input.phone; }
    if (input.country !== undefined) { address.country = input.country.trim(); changes.country = input.country; }
    if (input.state !== undefined) { address.state = input.state; changes.state = input.state; }
    if (input.city !== undefined) { address.city = input.city; changes.city = input.city; }
    if (input.zone !== undefined) { address.zone = input.zone; changes.zone = input.zone; }
    if (input.addressLine1 !== undefined) { address.addressLine1 = input.addressLine1.trim(); changes.addressLine1 = input.addressLine1; }
    if (input.addressLine2 !== undefined) { address.addressLine2 = input.addressLine2; changes.addressLine2 = input.addressLine2; }
    if (input.reference !== undefined) { address.reference = input.reference; changes.reference = input.reference; }
    if (input.latitude !== undefined) {
      address.latitude = input.latitude !== null ? String(input.latitude) : null;
      changes.latitude = input.latitude;
    }
    if (input.longitude !== undefined) {
      address.longitude = input.longitude !== null ? String(input.longitude) : null;
      changes.longitude = input.longitude;
    }
    if (input.isDefault !== undefined) { address.isDefault = input.isDefault; changes.isDefault = input.isDefault; }

    address.updatedBy = input.actorUserId !== null ? String(input.actorUserId) : null;
    address.updatedAt = new Date();

    const saved = await this.addressRepository.save(address);

    if (Object.keys(changes).length > 0) {
      await this.insertAuditLog({
        entityName: 'buyer_addresses',
        entityId: input.addressId,
        action: AuditAction.UPDATE,
        actorProfileId: input.actorProfileId,
        requestId: input.requestId,
        changes,
      });
    }

    return saved;
  }

  async softDeleteAddress(id: number, actor: ActorContext) {
    const address = await this.getAddress(id);
    address.deletedAt = new Date();
    address.updatedBy = actor.actorUserId !== null ? String(actor.actorUserId) : null;
    address.updatedAt = new Date();
    await this.addressRepository.save(address);

    await this.insertAuditLog({
      entityName: 'buyer_addresses',
      entityId: id,
      action: AuditAction.DELETE,
      actorProfileId: actor.actorProfileId,
      requestId: actor.requestId,
      changes: { deletedAt: address.deletedAt },
    });

    return { success: true };
  }

  async setDefaultAddress(userId: number, addressId: number, actor: ActorContext) {
    const address = await this.getAddress(addressId);
    if (address.userId !== String(userId)) {
      throw new BadRequestException('Address does not belong to user');
    }

    await this.clearDefaultAddresses(userId);

    address.isDefault = true;
    address.updatedBy = actor.actorUserId !== null ? String(actor.actorUserId) : null;
    address.updatedAt = new Date();
    const saved = await this.addressRepository.save(address);

    await this.insertAuditLog({
      entityName: 'buyer_addresses',
      entityId: addressId,
      action: AuditAction.UPDATE,
      actorProfileId: actor.actorProfileId,
      requestId: actor.requestId,
      changes: { isDefault: true },
    });

    return saved;
  }

  // ═══════════════════════════════════════════════════════════════════════
  //  CARTS
  // ═══════════════════════════════════════════════════════════════════════

  async listActiveCarts(userId: number) {
    const carts = await this.cartRepository.find({
      where: { userId: String(userId), status: CartStatus.ACTIVE, deletedAt: IsNull() },
      order: { updatedAt: 'DESC' },
    });

    // Enrich with items count and subtotal
    const enriched = await Promise.all(
      carts.map(async (cart) => {
        const items = await this.cartItemRepository.find({
          where: { cartId: cart.id },
        });
        const itemsCount = items.reduce((sum, i) => sum + i.quantity, 0);
        const subtotal = items.reduce(
          (sum, i) => sum + Number(i.unitPrice) * i.quantity,
          0,
        );
        return {
          ...cart,
          itemsCount,
          subtotal: subtotal.toFixed(2),
        };
      }),
    );

    return enriched;
  }

  async getCartWithItems(cartId: number) {
    const cart = await this.cartRepository.findOne({
      where: { id: String(cartId), deletedAt: IsNull() },
    });
    if (!cart) {
      throw new NotFoundException(`Cart ${cartId} not found`);
    }

    const items = await this.cartItemRepository.find({
      where: { cartId: String(cartId) },
      order: { createdAt: 'ASC' },
    });

    const subtotal = items.reduce(
      (sum, i) => sum + Number(i.unitPrice) * i.quantity,
      0,
    );

    return {
      ...cart,
      items,
      subtotal: subtotal.toFixed(2),
    };
  }

  async addToCart(input: AddToCartInput) {
    if (input.quantity <= 0) {
      throw new BadRequestException('quantity must be greater than 0');
    }
    if (input.unitPrice < 0) {
      throw new BadRequestException('unitPrice cannot be negative');
    }

    // Find or create active cart for user+store
    let cart = await this.cartRepository.findOne({
      where: {
        userId: String(input.userId),
        storeId: String(input.storeId),
        status: CartStatus.ACTIVE,
        deletedAt: IsNull(),
      },
    });

    if (!cart) {
      cart = await this.cartRepository.save(
        this.cartRepository.create({
          userId: String(input.userId),
          storeId: String(input.storeId),
          status: CartStatus.ACTIVE,
          currencyCode: 'GTQ',
          createdBy: input.actorUserId !== null ? String(input.actorUserId) : null,
          updatedBy: input.actorUserId !== null ? String(input.actorUserId) : null,
        }),
      );

      await this.insertAuditLog({
        entityName: 'carts',
        entityId: Number(cart.id),
        action: AuditAction.INSERT,
        actorProfileId: input.actorProfileId,
        requestId: input.requestId,
        changes: { userId: input.userId, storeId: input.storeId },
      });
    }

    // Check if product already exists in cart
    let item = await this.cartItemRepository.findOne({
      where: {
        cartId: cart.id,
        productId: String(input.productId),
      },
    });

    if (item) {
      // Update quantity
      item.quantity += input.quantity;
      item.unitPrice = String(input.unitPrice);
      if (input.productSnapshot) {
        item.productSnapshot = input.productSnapshot;
      }
      item.updatedBy = input.actorUserId !== null ? String(input.actorUserId) : null;
      item.updatedAt = new Date();
      item = await this.cartItemRepository.save(item);
    } else {
      // Insert new item
      item = await this.cartItemRepository.save(
        this.cartItemRepository.create({
          cartId: cart.id,
          productId: String(input.productId),
          quantity: input.quantity,
          unitPrice: String(input.unitPrice),
          productSnapshot: input.productSnapshot ?? null,
          createdBy: input.actorUserId !== null ? String(input.actorUserId) : null,
          updatedBy: input.actorUserId !== null ? String(input.actorUserId) : null,
        }),
      );
    }

    // Touch cart updatedAt
    cart.updatedAt = new Date();
    cart.updatedBy = input.actorUserId !== null ? String(input.actorUserId) : null;
    await this.cartRepository.save(cart);

    return { cart, item };
  }

  async updateCartItemQuantity(
    cartId: number,
    itemId: number,
    quantity: number,
    actor: ActorContext,
  ) {
    if (quantity <= 0) {
      throw new BadRequestException('quantity must be greater than 0');
    }

    const item = await this.cartItemRepository.findOne({
      where: { id: String(itemId), cartId: String(cartId) },
    });
    if (!item) {
      throw new NotFoundException(`Cart item ${itemId} not found in cart ${cartId}`);
    }

    item.quantity = quantity;
    item.updatedBy = actor.actorUserId !== null ? String(actor.actorUserId) : null;
    item.updatedAt = new Date();
    const saved = await this.cartItemRepository.save(item);

    // Touch cart
    await this.cartRepository.update(String(cartId), {
      updatedAt: new Date(),
      updatedBy: actor.actorUserId !== null ? String(actor.actorUserId) : null,
    });

    return saved;
  }

  async removeCartItem(cartId: number, itemId: number, actor: ActorContext) {
    const item = await this.cartItemRepository.findOne({
      where: { id: String(itemId), cartId: String(cartId) },
    });
    if (!item) {
      throw new NotFoundException(`Cart item ${itemId} not found in cart ${cartId}`);
    }

    await this.cartItemRepository.remove(item);

    // Touch cart
    await this.cartRepository.update(String(cartId), {
      updatedAt: new Date(),
      updatedBy: actor.actorUserId !== null ? String(actor.actorUserId) : null,
    });

    // If no items left, optionally delete the cart
    const remainingItems = await this.cartItemRepository.count({
      where: { cartId: String(cartId) },
    });
    if (remainingItems === 0) {
      await this.cartRepository.update(String(cartId), {
        status: CartStatus.ABANDONED,
        deletedAt: new Date(),
      });
    }

    return { success: true };
  }

  async deleteCart(cartId: number, actor: ActorContext) {
    const cart = await this.cartRepository.findOne({
      where: { id: String(cartId), deletedAt: IsNull() },
    });
    if (!cart) {
      throw new NotFoundException(`Cart ${cartId} not found`);
    }

    cart.status = CartStatus.ABANDONED;
    cart.deletedAt = new Date();
    cart.updatedBy = actor.actorUserId !== null ? String(actor.actorUserId) : null;
    cart.updatedAt = new Date();
    await this.cartRepository.save(cart);

    await this.insertAuditLog({
      entityName: 'carts',
      entityId: cartId,
      action: AuditAction.DELETE,
      actorProfileId: actor.actorProfileId,
      requestId: actor.requestId,
      changes: { status: CartStatus.ABANDONED },
    });

    return { success: true };
  }

  // ═══════════════════════════════════════════════════════════════════════
  //  ORDERS (checkout, listing, detail, status, cancel)
  // ═══════════════════════════════════════════════════════════════════════

  async checkout(input: CheckoutInput) {
    // 1. Validate cart
    const cart = await this.cartRepository.findOne({
      where: {
        id: String(input.cartId),
        userId: String(input.userId),
        status: CartStatus.ACTIVE,
        deletedAt: IsNull(),
      },
    });
    if (!cart) {
      throw new BadRequestException('Cart not found or already checked out');
    }

    const cartItems = await this.cartItemRepository.find({
      where: { cartId: cart.id },
    });
    if (cartItems.length === 0) {
      throw new BadRequestException('Cart is empty');
    }

    // 2. Validate address if delivery/shipping
    if (
      input.fulfillmentType !== FulfillmentType.PICKUP &&
      input.addressId
    ) {
      const address = await this.addressRepository.findOne({
        where: { id: String(input.addressId), deletedAt: IsNull() },
      });
      if (!address) {
        throw new BadRequestException('Delivery address not found');
      }
    }

    // 3. Calculate totals
    const subtotal = cartItems.reduce(
      (sum, i) => sum + Number(i.unitPrice) * i.quantity,
      0,
    );
    const deliveryFee = input.deliveryFee ?? 0;
    const total = subtotal + deliveryFee;

    // 4. Generate order number: ISY-YYYYMMDD-XXXXX
    const now = new Date();
    const dateStr = now.toISOString().slice(0, 10).replace(/-/g, '');
    const random = String(Math.floor(10000 + Math.random() * 90000));
    const orderNumber = `ISY-${dateStr}-${random}`;

    // 5. Create order
    const order = await this.orderRepository.save(
      this.orderRepository.create({
        userId: String(input.userId),
        cartId: cart.id,
        storeId: cart.storeId,
        addressId: input.addressId ? String(input.addressId) : null,
        orderNumber,
        fulfillmentType: input.fulfillmentType,
        currencyCode: cart.currencyCode,
        subtotal: subtotal.toFixed(2),
        deliveryFee: deliveryFee.toFixed(2),
        total: total.toFixed(2),
        paymentMethod: input.paymentMethod,
        status: OrderStatus.PENDING_PAYMENT,
        notes: input.notes ?? null,
        createdBy: input.actorUserId !== null ? String(input.actorUserId) : null,
        updatedBy: input.actorUserId !== null ? String(input.actorUserId) : null,
      }),
    );

    // 6. Create order items from cart items
    const orderItems = cartItems.map((ci) =>
      this.orderItemRepository.create({
        orderId: order.id,
        productId: ci.productId,
        quantity: ci.quantity,
        unitPrice: ci.unitPrice,
        totalPrice: (Number(ci.unitPrice) * ci.quantity).toFixed(2),
        productSnapshot: ci.productSnapshot ?? { productId: ci.productId },
      }),
    );
    await this.orderItemRepository.save(orderItems);

    // 7. Insert initial status history
    await this.orderStatusHistoryRepository.save(
      this.orderStatusHistoryRepository.create({
        orderId: order.id,
        previousStatus: null,
        newStatus: OrderStatus.PENDING_PAYMENT,
        changedBy: input.actorUserId !== null ? String(input.actorUserId) : null,
        comment: 'Pedido creado',
      }),
    );

    // 8. Mark cart as checked out
    cart.status = CartStatus.CHECKED_OUT;
    cart.updatedAt = new Date();
    cart.updatedBy = input.actorUserId !== null ? String(input.actorUserId) : null;
    await this.cartRepository.save(cart);

    // 9. Audit log
    await this.insertAuditLog({
      entityName: 'orders',
      entityId: Number(order.id),
      action: AuditAction.INSERT,
      actorProfileId: input.actorProfileId,
      requestId: input.requestId,
      changes: {
        orderNumber,
        cartId: input.cartId,
        storeId: Number(cart.storeId),
        total,
      },
    });

    return {
      order,
      items: orderItems,
    };
  }

  async listOrders(
    userId: number,
    filters?: { status?: string; limit?: number; offset?: number },
  ) {
    const where: Record<string, unknown> = { userId: String(userId) };

    if (filters?.status) {
      // Support tab-based filtering
      const activeStatuses = [
        OrderStatus.PENDING_PAYMENT,
        OrderStatus.PAYMENT_SUBMITTED,
        OrderStatus.PAYMENT_VERIFIED,
        OrderStatus.CONFIRMED,
        OrderStatus.PREPARING,
        OrderStatus.READY_FOR_PICKUP,
        OrderStatus.OUT_FOR_DELIVERY,
        OrderStatus.SHIPPED,
      ];
      const completedStatuses = [OrderStatus.DELIVERED];
      const cancelledStatuses = [
        OrderStatus.CANCELLED,
        OrderStatus.REJECTED,
        OrderStatus.REFUNDED,
      ];

      if (filters.status === 'active') {
        where.status = In(activeStatuses);
      } else if (filters.status === 'completed') {
        where.status = In(completedStatuses);
      } else if (filters.status === 'cancelled') {
        where.status = In(cancelledStatuses);
      } else if (
        Object.values(OrderStatus).includes(filters.status as OrderStatus)
      ) {
        where.status = filters.status as OrderStatus;
      }
    }

    return this.orderRepository.find({
      where,
      order: { createdAt: 'DESC' },
      take: filters?.limit ?? 50,
      skip: filters?.offset ?? 0,
    });
  }

  async getOrderDetail(orderId: number) {
    const order = await this.orderRepository.findOne({
      where: { id: String(orderId) },
    });
    if (!order) {
      throw new NotFoundException(`Order ${orderId} not found`);
    }

    const [items, payments, statusHistory] = await Promise.all([
      this.orderItemRepository.find({
        where: { orderId: String(orderId) },
        order: { createdAt: 'ASC' },
      }),
      this.orderPaymentRepository.find({
        where: { orderId: String(orderId) },
        order: { createdAt: 'DESC' },
      }),
      this.orderStatusHistoryRepository.find({
        where: { orderId: String(orderId) },
        order: { createdAt: 'ASC' },
      }),
    ]);

    return {
      ...order,
      items,
      payments,
      statusHistory,
    };
  }

  async advanceOrderStatus(input: AdvanceOrderStatusInput) {
    const order = await this.orderRepository.findOne({
      where: { id: String(input.orderId) },
    });
    if (!order) {
      throw new NotFoundException(`Order ${input.orderId} not found`);
    }

    const previousStatus = order.status;

    // Validate transition (basic validation)
    this.validateStatusTransition(previousStatus, input.newStatus);

    order.status = input.newStatus;
    order.updatedAt = new Date();
    order.updatedBy = input.actorUserId !== null ? String(input.actorUserId) : null;
    await this.orderRepository.save(order);

    // Insert status history
    await this.orderStatusHistoryRepository.save(
      this.orderStatusHistoryRepository.create({
        orderId: String(input.orderId),
        previousStatus,
        newStatus: input.newStatus,
        changedBy: input.actorUserId !== null ? String(input.actorUserId) : null,
        comment: input.comment ?? null,
      }),
    );

    await this.insertAuditLog({
      entityName: 'orders',
      entityId: input.orderId,
      action: AuditAction.STATUS_CHANGE,
      actorProfileId: input.actorProfileId,
      requestId: input.requestId,
      changes: { previousStatus, newStatus: input.newStatus },
    });

    return order;
  }

  async registerPayment(input: RegisterPaymentInput) {
    const order = await this.orderRepository.findOne({
      where: { id: String(input.orderId) },
    });
    if (!order) {
      throw new NotFoundException(`Order ${input.orderId} not found`);
    }

    if (input.amount <= 0) {
      throw new BadRequestException('Payment amount must be positive');
    }

    const payment = await this.orderPaymentRepository.save(
      this.orderPaymentRepository.create({
        orderId: String(input.orderId),
        paymentMethod: input.paymentMethod,
        amount: input.amount.toFixed(2),
        status: PaymentStatus.SUBMITTED,
        transactionReference: input.transactionReference ?? null,
        paymentProofUrl: input.paymentProofUrl ?? null,
        gatewayName: input.gatewayName ?? null,
        gatewayTransactionId: input.gatewayTransactionId ?? null,
        gatewayResponse: input.gatewayResponse ?? null,
        createdBy: input.actorUserId !== null ? String(input.actorUserId) : null,
        updatedBy: input.actorUserId !== null ? String(input.actorUserId) : null,
      }),
    );

    // Auto-advance order status if currently pending_payment
    if (order.status === OrderStatus.PENDING_PAYMENT) {
      await this.advanceOrderStatus({
        orderId: input.orderId,
        newStatus: OrderStatus.PAYMENT_SUBMITTED,
        actorProfileId: input.actorProfileId,
        actorUserId: input.actorUserId,
        requestId: input.requestId,
        comment: 'Pago registrado',
      });
    }

    await this.insertAuditLog({
      entityName: 'order_payments',
      entityId: Number(payment.id),
      action: AuditAction.INSERT,
      actorProfileId: input.actorProfileId,
      requestId: input.requestId,
      changes: {
        orderId: input.orderId,
        amount: input.amount,
        paymentMethod: input.paymentMethod,
      },
    });

    return payment;
  }

  async cancelOrder(orderId: number, actor: ActorContext, reason?: string) {
    const order = await this.orderRepository.findOne({
      where: { id: String(orderId) },
    });
    if (!order) {
      throw new NotFoundException(`Order ${orderId} not found`);
    }

    const nonCancellable: OrderStatus[] = [
      OrderStatus.DELIVERED,
      OrderStatus.CANCELLED,
      OrderStatus.REJECTED,
      OrderStatus.REFUNDED,
    ];
    if (nonCancellable.includes(order.status)) {
      throw new BadRequestException(
        `Cannot cancel order in status: ${order.status}`,
      );
    }

    const previousStatus = order.status;
    order.status = OrderStatus.CANCELLED;
    order.updatedAt = new Date();
    order.updatedBy = actor.actorUserId !== null ? String(actor.actorUserId) : null;
    await this.orderRepository.save(order);

    await this.orderStatusHistoryRepository.save(
      this.orderStatusHistoryRepository.create({
        orderId: String(orderId),
        previousStatus,
        newStatus: OrderStatus.CANCELLED,
        changedBy: actor.actorUserId !== null ? String(actor.actorUserId) : null,
        comment: reason ?? 'Pedido cancelado por el usuario',
      }),
    );

    await this.insertAuditLog({
      entityName: 'orders',
      entityId: orderId,
      action: AuditAction.STATUS_CHANGE,
      actorProfileId: actor.actorProfileId,
      requestId: actor.requestId,
      changes: { previousStatus, newStatus: OrderStatus.CANCELLED, reason },
    });

    return order;
  }

  // ═══════════════════════════════════════════════════════════════════════
  //  AUDIT LOGS
  // ═══════════════════════════════════════════════════════════════════════

  async listAuditLogs(filters: AuditLogFilters) {
    const where: Record<string, unknown> = {};
    if (filters.entityName) where.entityName = filters.entityName;
    if (filters.entityId) where.entityId = String(filters.entityId);
    if (filters.action) where.action = filters.action;
    if (filters.actorProfileId) where.actorProfileId = String(filters.actorProfileId);

    return this.auditLogRepository.find({
      where,
      order: { createdAt: 'DESC' },
      take: filters.limit ?? 100,
    });
  }

  // ═══════════════════════════════════════════════════════════════════════
  //  PRIVATE HELPERS
  // ═══════════════════════════════════════════════════════════════════════

  private async clearDefaultAddresses(userId: number) {
    await this.addressRepository.update(
      { userId: String(userId), isDefault: true, deletedAt: IsNull() },
      { isDefault: false },
    );
  }

  private validateAddressInput(input: CreateAddressInput) {
    if (!input.label?.trim()) {
      throw new BadRequestException('label is required');
    }
    if (!input.contactName?.trim()) {
      throw new BadRequestException('contactName is required');
    }
    if (!input.country?.trim()) {
      throw new BadRequestException('country is required');
    }
    if (!input.addressLine1?.trim()) {
      throw new BadRequestException('addressLine1 is required');
    }
    if (!Object.values(AddressType).includes(input.addressType)) {
      throw new BadRequestException('addressType must be home, work, or other');
    }
  }

  private validateStatusTransition(
    current: OrderStatus,
    next: OrderStatus,
  ) {
    // Allowed transitions map
    const allowedTransitions: Record<OrderStatus, OrderStatus[]> = {
      [OrderStatus.PENDING_PAYMENT]: [
        OrderStatus.PAYMENT_SUBMITTED,
        OrderStatus.CANCELLED,
      ],
      [OrderStatus.PAYMENT_SUBMITTED]: [
        OrderStatus.PAYMENT_VERIFIED,
        OrderStatus.REJECTED,
        OrderStatus.CANCELLED,
      ],
      [OrderStatus.PAYMENT_VERIFIED]: [
        OrderStatus.CONFIRMED,
        OrderStatus.REJECTED,
        OrderStatus.REFUNDED,
      ],
      [OrderStatus.CONFIRMED]: [
        OrderStatus.PREPARING,
        OrderStatus.CANCELLED,
        OrderStatus.REFUNDED,
      ],
      [OrderStatus.PREPARING]: [
        OrderStatus.READY_FOR_PICKUP,
        OrderStatus.OUT_FOR_DELIVERY,
        OrderStatus.SHIPPED,
        OrderStatus.CANCELLED,
      ],
      [OrderStatus.READY_FOR_PICKUP]: [
        OrderStatus.DELIVERED,
        OrderStatus.CANCELLED,
      ],
      [OrderStatus.OUT_FOR_DELIVERY]: [
        OrderStatus.DELIVERED,
        OrderStatus.CANCELLED,
      ],
      [OrderStatus.SHIPPED]: [
        OrderStatus.DELIVERED,
        OrderStatus.CANCELLED,
      ],
      [OrderStatus.DELIVERED]: [OrderStatus.REFUNDED],
      [OrderStatus.CANCELLED]: [],
      [OrderStatus.REJECTED]: [],
      [OrderStatus.REFUNDED]: [],
    };

    const allowed = allowedTransitions[current] ?? [];
    if (!allowed.includes(next)) {
      throw new BadRequestException(
        `Cannot transition from ${current} to ${next}`,
      );
    }
  }

  private async insertAuditLog(input: {
    entityName: string;
    entityId: number;
    action: AuditAction;
    actorProfileId: number | null;
    requestId: string | null;
    changes: Record<string, unknown>;
  }) {
    await this.auditLogRepository.save(
      this.auditLogRepository.create({
        entityName: input.entityName,
        entityId: String(input.entityId),
        action: input.action,
        actorProfileId:
          input.actorProfileId !== null ? String(input.actorProfileId) : null,
        requestId: input.requestId,
        changes: input.changes,
      }),
    );
  }
}
