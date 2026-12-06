import type { AddressSnapshot, AddressType, BuyerAddress } from '../database/schema.js';

export interface AddressView {
  id: number;
  label: string;
  addressType: AddressType;
  contactName: string;
  phone: string | null;
  country: string;
  state: string | null;
  city: string | null;
  zone: string | null;
  addressLine1: string;
  addressLine2: string | null;
  reference: string | null;
  latitude: number | null;
  longitude: number | null;
  isDefault: boolean;
  createdAt: string;
  updatedAt: string;
}

const coord = (v: string | null): number | null => (v === null ? null : Number(v));

export const toAddressView = (a: BuyerAddress): AddressView => ({
  id: a.id,
  label: a.label,
  addressType: a.addressType,
  contactName: a.contactName,
  phone: a.phone,
  country: a.country,
  state: a.state,
  city: a.city,
  zone: a.zone,
  addressLine1: a.addressLine1,
  addressLine2: a.addressLine2,
  reference: a.reference,
  latitude: coord(a.latitude),
  longitude: coord(a.longitude),
  isDefault: a.isDefault,
  createdAt: a.createdAt.toISOString(),
  updatedAt: a.updatedAt.toISOString(),
});

/** Foto de la dirección que se guarda en el pedido. */
export const toAddressSnapshot = (a: BuyerAddress): AddressSnapshot => ({
  label: a.label,
  contactName: a.contactName,
  phone: a.phone,
  country: a.country,
  state: a.state,
  city: a.city,
  zone: a.zone,
  addressLine1: a.addressLine1,
  addressLine2: a.addressLine2,
  reference: a.reference,
  latitude: coord(a.latitude),
  longitude: coord(a.longitude),
});
