/// A trip's number as the app shows it: a long one is its last 9 signs
/// (Ride completed, Support).
String shortTripId(String id) =>
    id.length > 12 ? '…${id.substring(id.length - 9)}' : id;
