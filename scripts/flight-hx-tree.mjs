import { flightProducer } from '../lime/tools/flight/flight-producer.mjs';

export function flightHxTree(flight) {
  return flightProducer(flight, { fetch: true, web: true, rebuildCommand: 'a lime html5 build' });
}
