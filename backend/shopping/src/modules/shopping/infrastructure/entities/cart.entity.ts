import { Column, Entity, PrimaryGeneratedColumn } from 'typeorm';
import { CartStatus } from '../../domain/shopping.enums.js';

@Entity({ name: 'carts' })
export class CartEntity {
  @PrimaryGeneratedColumn({ type: 'bigint' })
  id!: string;

  @Column({ name: 'user_id', type: 'bigint' })
  userId!: string;

  @Column({ name: 'store_id', type: 'bigint' })
  storeId!: string;

  @Column({ type: 'enum', enum: CartStatus, default: CartStatus.ACTIVE })
  status!: CartStatus;

  @Column({ name: 'currency_code', type: 'char', length: 3, default: 'GTQ' })
  currencyCode!: string;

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

  @Column({ name: 'deleted_at', type: 'timestamptz', nullable: true })
  deletedAt!: Date | null;
}
