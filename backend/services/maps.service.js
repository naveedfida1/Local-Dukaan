const axios = require('axios');
const { env, isPlaceholder } = require('../config/env');
const { DEFAULT_DELIVERY_RADIUS_KM, EARTH_RADIUS_KM } = require('../utils/constants');
const { normalizeLocation } = require('../utils/helpers');

const toRadians = (degrees) => (Number(degrees) * Math.PI) / 180;

/**
 * Calculates great-circle distance in kilometers using the Haversine formula.
 */
const calculateHaversineDistance = (origin, destination) => {
  const p1 = normalizeLocation(origin);
  const p2 = normalizeLocation(destination);
  if (!p1 || !p2) return null;

  const dLat = toRadians(p2.lat - p1.lat);
  const dLng = toRadians(p2.lng - p1.lng);

  const a =
    Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos(toRadians(p1.lat)) *
      Math.cos(toRadians(p2.lat)) *
      Math.sin(dLng / 2) *
      Math.sin(dLng / 2);

  const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  const distanceKm = EARTH_RADIUS_KM * c;
  return Math.round(distanceKm * 100) / 100;
};

const estimateDeliveryTimeMinutes = (distanceKm) => {
  if (distanceKm === null || distanceKm === undefined) return 30;
  return Math.max(15, Math.round(12 + Number(distanceKm) * 5));
};

/**
 * Filters and ranks nearby vendors by Haversine distance from customer coordinates.
 */
const findNearbyVendors = ({
  lat,
  lng,
  radiusKm = DEFAULT_DELIVERY_RADIUS_KM,
  vendors = [],
  shopType,
  vendorModel,
  onlyOpen = false,
  respectVendorRadius = true,
  sortBy = 'distance',
}) => {
  const origin = normalizeLocation({ lat, lng });
  if (!origin) return [];

  const maxRadius = Math.max(0.5, Number(radiusKm) || DEFAULT_DELIVERY_RADIUS_KM);

  const nearby = vendors
    .filter((vendor) => vendor.isActive !== false && normalizeLocation(vendor.location))
    .filter((vendor) => (shopType ? vendor.shopType === shopType : true))
    .filter((vendor) => (vendorModel ? vendor.vendorModel === vendorModel : true))
    .filter((vendor) => (onlyOpen ? vendor.isCurrentlyOpen : true))
    .map((vendor) => {
      const distanceKm = calculateHaversineDistance(origin, vendor.location);
      const vendorRadius = Number(vendor.deliveryRadius || DEFAULT_DELIVERY_RADIUS_KM);
      return {
        ...vendor,
        distanceKm,
        estimatedDeliveryMinutes: estimateDeliveryTimeMinutes(distanceKm),
        withinVendorDeliveryRadius: distanceKm <= vendorRadius,
      };
    })
    .filter((vendor) => {
      if (vendor.distanceKm === null || vendor.distanceKm > maxRadius) return false;
      if (respectVendorRadius && !vendor.withinVendorDeliveryRadius) return false;
      return true;
    });

  if (sortBy === 'rating') {
    nearby.sort((a, b) => b.rating - a.rating || a.distanceKm - b.distanceKm);
  } else {
    nearby.sort((a, b) => a.distanceKm - b.distanceKm || b.rating - a.rating);
  }

  return nearby;
};

const isGoogleMapsConfigured = () => !isPlaceholder(env.GOOGLE_MAPS_API_KEY);

const geocodeAddress = async (address) => {
  if (!address || !isGoogleMapsConfigured()) return null;

  const response = await axios.get('https://maps.googleapis.com/maps/api/geocode/json', {
    params: {
      address,
      region: 'pk',
      key: env.GOOGLE_MAPS_API_KEY,
    },
    timeout: 10000,
  });

  const first = response.data?.results?.[0];
  if (!first) return null;

  return {
    lat: first.geometry.location.lat,
    lng: first.geometry.location.lng,
    formattedAddress: first.formatted_address,
  };
};

const reverseGeocode = async (lat, lng) => {
  const loc = normalizeLocation({ lat, lng });
  if (!loc || !isGoogleMapsConfigured()) return null;

  const response = await axios.get('https://maps.googleapis.com/maps/api/geocode/json', {
    params: {
      latlng: `${loc.lat},${loc.lng}`,
      key: env.GOOGLE_MAPS_API_KEY,
    },
    timeout: 10000,
  });

  const first = response.data?.results?.[0];
  if (!first) return null;

  return {
    formattedAddress: first.formatted_address,
    placeId: first.place_id,
    addressComponents: first.address_components || [],
  };
};

const getDistanceMatrix = async (origin, destinations = []) => {
  const validOrigin = normalizeLocation(origin);
  if (!validOrigin || destinations.length === 0) return [];

  if (!isGoogleMapsConfigured()) {
    return destinations.map((dest) => {
      const distanceKm = calculateHaversineDistance(validOrigin, dest);
      return {
        distanceKm,
        durationMinutes: estimateDeliveryTimeMinutes(distanceKm),
        source: 'haversine',
      };
    });
  }

  try {
    const destParam = destinations
      .map((d) => normalizeLocation(d))
      .filter(Boolean)
      .map((d) => `${d.lat},${d.lng}`)
      .join('|');

    const response = await axios.get('https://maps.googleapis.com/maps/api/distancematrix/json', {
      params: {
        origins: `${validOrigin.lat},${validOrigin.lng}`,
        destinations: destParam,
        mode: 'driving',
        key: env.GOOGLE_MAPS_API_KEY,
      },
      timeout: 10000,
    });

    const elements = response.data?.rows?.[0]?.elements || [];
    return destinations.map((dest, idx) => {
      const el = elements[idx];
      if (el && el.status === 'OK') {
        return {
          distanceKm: Math.round((el.distance.value / 1000) * 100) / 100,
          durationMinutes: Math.max(5, Math.round(el.duration.value / 60)),
          source: 'google_maps',
        };
      }
      const distanceKm = calculateHaversineDistance(validOrigin, dest);
      return {
        distanceKm,
        durationMinutes: estimateDeliveryTimeMinutes(distanceKm),
        source: 'haversine_fallback',
      };
    });
  } catch (_err) {
    return destinations.map((dest) => {
      const distanceKm = calculateHaversineDistance(validOrigin, dest);
      return {
        distanceKm,
        durationMinutes: estimateDeliveryTimeMinutes(distanceKm),
        source: 'haversine_fallback',
      };
    });
  }
};

module.exports = {
  toRadians,
  calculateHaversineDistance,
  estimateDeliveryTimeMinutes,
  findNearbyVendors,
  isGoogleMapsConfigured,
  geocodeAddress,
  reverseGeocode,
  getDistanceMatrix,
};
