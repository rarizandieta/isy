import { Column, Entity, PrimaryGeneratedColumn } from 'typeorm';
import {
  FulfillmentType,
  OrderStatus,
  PaymentMethod,
} from '../../domain/shopping.enums.js';

@Entity({ name: 'orders' })
export class OrderEntity {
  @PrimaryGeneratedColumn({ type: 'bigint' })
  id!: string;

  @Column({ name: 'user_id', type: 'bigint' })
  userId!: string;

  @Column({ name: 'cart_id', type: 'bigint', nullable: true })
  cartId!: string | null;

  @Column({ name: 'store_id', type: 'bigint' })
  storeId!: string;

  @Column({ name: 'address_id', type: 'bigint', nullable: true })
  addressId!: string | null;

  @Column({ name: 'order_number', type: 'varchar', length: 50, unique: true })
  orderNumber!: string;

  @Column({ name: 'fulfillment_type', type: 'enum', enum: FulfillmentType })
  fulfillmentType!: FulfillmentType;

  @Column({ name: 'currency_code', type: 'char', length: 3, default: 'GTQ' })
  currencyCode!: string;

  @Column({ type: 'numeric', precision: 12, scale: 2 })
  subtotal!: string;

  @Column({ name: 'delivery_fee', type: 'numeric', precision: 12, scale: 2, default: 0 })
  deliveryFee!: string;

  @Column({ type: 'numeric', precision: 12, scale: 2 })
  total!: string;

  @Column({ name: 'payment_method', type: 'enum', enum: PaymentMethod })
  paymentMethod!: PaymentMethod;

  @Column({ type: 'enum', enum: OrderStatus, default: OrderStatus.PENDING_PAYMENT })
  status!: OrderStatus;

  @Column({ type: 'text', nullable: true })
  notes!: string | null;

  @Column({ name: 'created_at', type: 'timestamptz' })
  createdAt!: Date;

  @Column({ name: 'created_by', type: 'bigint', nullable: true })
  createdBy!: string | null;

  @Column({ name: 'updated_at', type: 'timestamptz' })
  updatedAt!: Date;

  @Column({ name: 'updated_by', type: 'bigint', nullable: true })
  updatedBy!: string | null;
}
