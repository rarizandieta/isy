import type { Cart, CartItem } from '../database/schema.js';
import { centsToNumber, toCents } from '../domain/money.js';

export interface CartItemView {
  id: number;
  productId: number;
  name: string;
  unitName: string | null;
  imageUrl: string | null;
  unitPrice: number;
  quantity: number;
  lineTotal: number;
}

export interface CartView {
  id: number;
  storeId: number;
  storeName: string;
  storeLogoUrl: string | null;
  storeAccentColor: string | null;
  items: CartItemView[];
  /** Unidades totales (suma de cantidades). */
  itemsCount: number;
  subtotal: number;
  updatedAt: string;
}

/** Subtotal del carrito en centavos. */
export const cartSubtotalCents = (items: CartItem[]): number =>
  items.reduce((sum, i) => sum + (toCents(i.unitPrice) ?? 0) * i.quantity, 0);

export const toCartView = (cart: Cart, items: CartItem[]): CartView => ({
  id: cart.id,
  storeId: cart.storeId,
  storeName: cart.storeName,
  storeLogoUrl: cart.storeLogoUrl,
  storeAccentColor: cart.storeAccentColor,
  items: items.map((i) => {
    const unit = toCents(i.unitPrice) ?? 0;
    return {
      id: i.id,
      productId: i.productId,
      name: i.name,
      unitName: i.unitName,
      imageUrl: i.imageUrl,
      unitPrice: centsToNumber(unit),
      quantity: i.quantity,
      lineTotal: centsToNumber(unit * i.quantity),
    };
  }),
  itemsCount: items.reduce((n, i) => n + i.quantity, 0),
  subtotal: centsToNumber(cartSubtotalCents(items)),
  updatedAt: cart.updatedAt.toISOString(),
});
