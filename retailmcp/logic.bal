// Business logic shared by the REST services (main.bal) and the MCP server (mcp_server.bal).
// Functions return a plain string for "not found / not allowed" so both callers can pass
// it straight back (REST wraps it in ErrorResponse, MCP returns it as the tool result).
//
// STATELESS: the seeded data (data_mappings.bal) is read-only. The action tools validate their input and
// answer with a fresh random number, but store nothing: a placed order or a started return does not show up
// in getOrders / getReturns afterwards, and every return is accepted for any order number in the NV-1234
// format (no ownership, "already returned" or date checks). Whether a return is refunded automatically
// (≤ €100) or reviewed by a Returns Agent is the return-refund workflow's decision, not the backend's.
import ballerina/random;

// Order numbers are "NV-" + 4 digits (NV-4675); return ids "RET-" + 4 digits.
final string:RegExp ORDER_ID = re `NV-[0-9]{4}`;
final string:RegExp RETURN_ID = re `RET-[0-9]{4}`;

function randomId(string prefix) returns string =>
    prefix + "-" + (checkpanic random:createIntInRange(1000, 10000)).toString();

// "€1,249" / "€42.50" — decimal:toString() would give "1.249E+3" after arithmetic.
function eur(decimal d) returns string {
    string s = (<float>d.abs().round(2)).toFixedString(2);
    string whole = s.substring(0, s.length() - 3);
    string cents = s.substring(s.length() - 2);
    string grouped = "";
    int n = whole.length();
    foreach int i in 0 ..< n {
        if i > 0 && (n - i) % 3 == 0 {
            grouped += ",";
        }
        grouped += whole[i];
    }
    return (d < 0d ? "-€" : "€") + grouped + (cents == "00" ? "" : "." + cents);
}

function noMember(string username) returns string => "No Nordvik Studio member found for username: " + username;

function findMember(string username) returns Member|string {
    Member? m = memberDatabase[username];
    return m is () ? noMember(username) : m;
}

function getOrdersOf(string username) returns Order[]|string {
    Member|string m = findMember(username);
    return m is string ? m : orderDatabase[username] ?: [];
}

function getReturnsOf(string username) returns ReturnRequest[]|string {
    Member|string m = findMember(username);
    return m is string ? m : returnDatabase[username] ?: [];
}

// query matches name, category, colour or material (case-insensitive, every word must match); size keeps only
// products with that size in stock. Both may be empty.
function searchProductsFor(string query, string size) returns Product[] {
    string[] words = from string w in re `\s+`.split(query.trim().toLowerAscii()) where w != "" select w;
    string sz = size.trim().toUpperAscii();
    return from Product p in productCatalog
        let string text = (p.name + " " + p.category + " " + p.colour + " " + p.material).toLowerAscii()
        where words.every(w => text.includes(w)) && (sz == "" || (p.stock[sz] ?: 0) > 0)
        select p;
}

function placeOrderOf(string username, string sku, string size) returns SuccessResponse|string {
    Member|string m = findMember(username);
    if m is string {
        return m;
    }
    if m?.organization is string {
        return username + " is a partner-organization user and cannot place customer orders.";
    }
    Product? p = productCatalog[sku.trim().toUpperAscii()];
    if p is () {
        return string `Unknown product ${sku}. Use searchProducts to find the SKU.`;
    }
    string sz = size.trim().toUpperAscii();
    int? units = p.stock[sz];
    if units is () {
        return string `${p.name} (${p.colour}) does not come in size ${size}. Sizes: ${string:'join(", ", ...p.stock.keys())}.`;
    }
    if units <= 0 {
        string[] inStock = from [string, int] [s, n] in p.stock.entries() where n > 0 select s;
        return string `${p.name} (${p.colour}) is sold out in size ${sz}. In stock: ${inStock.length() == 0 ? "none" : string:'join(", ", ...inStock)}.`;
    }
    string id = randomId("NV");
    return {message: string `Order ${id} placed: ${p.name} (${p.colour}, ${sz}) for ${eur(p.priceEur)}, paid with the card on file. Delivered to ${m.fullName}'s home address.`,
        success: true, id};
}

final string[] & readonly RETURN_REASONS = ["DAMAGED", "WRONG_ITEM", "NOT_AS_DESCRIBED", "CHANGED_MIND"];

function startReturnOf(string username, string orderId, string sku, string reason, string description, decimal? amountEur)
        returns SuccessResponse|string {
    Member|string m = findMember(username);
    if m is string {
        return m;
    }
    string oid = orderId.trim().toUpperAscii();
    if !ORDER_ID.isFullMatch(oid) {
        return string `${orderId} is not a valid order number: order numbers are NV- followed by 4 digits, e.g. NV-4675.`;
    }
    string r = reason.trim().toUpperAscii();
    if RETURN_REASONS.indexOf(r) is () {
        return string `Unknown reason ${reason}. Reasons: ${string:'join(", ", ...RETURN_REASONS)}.`;
    }
    Product? p = productCatalog[sku.trim().toUpperAscii()];
    decimal? amount = amountEur ?: p?.priceEur;
    if amount is decimal && amount <= 0d {
        return "The refund amount must be more than €0.";
    }
    string id = randomId("RET");
    string itemName = p is () ? sku.trim() : p.name;
    return {message: string `Return ${id} for ${itemName}${amount is decimal ? " (" + eur(amount) + ")" : ""} on order ${oid} submitted and pending review. SwiftParcel Logistics will collect the parcel, or bring the item to any Nordvik store.`,
        success: true, id};
}

function partnerRecordsOf(string username) returns PartnerRecord[]|string {
    Member|string m = findMember(username);
    if m is string {
        return m;
    }
    string? org = m?.organization;
    if org is () {
        return username + " is not a partner-organization user.";
    }
    PartnerRecord[] out = [];
    foreach [string, Member] [u, c] in memberDatabase.entries() {
        if org == SWIFTPARCEL {
            foreach ReturnRequest r in returnDatabase[u] ?: [] {
                if r.pickupBy == SWIFTPARCEL {
                    out.push({kind: "RETURN_PICKUP", reference: r.returnId, orderId: r.orderId, customerName: c.fullName,
                        memberId: c.memberId, city: c.city, items: r.itemName, amountEur: r.amountEur, status: r.status,
                        date: r.submittedDate});
                }
            }
        } else if org == BALTIC {
            foreach Order o in orderDatabase[u] ?: [] {
                if o.store.includes(BALTIC) {
                    out.push({kind: "FRANCHISE_ORDER", reference: o.orderId, orderId: o.orderId, customerName: c.fullName,
                        memberId: c.memberId, city: c.city,
                        items: string:'join(", ", ...o.items.map(i => i.name + " (" + i.colour + ", " + i.size + ")")),
                        amountEur: o.totalEur, status: o.status, date: o.orderDate});
                }
            }
        }
    }
    return out;
}

function allOrders() returns MemberOverview[] =>
    from Member m in memberDatabase
    where m?.organization is ()
    select {...m, orders: orderDatabase[m.username] ?: [], 'returns: returnDatabase[m.username] ?: []};

final string[] & readonly RETURN_STATUSES = ["PENDING", "APPROVED", "REJECTED", "REFUNDED"];

function allReturns() returns AgentReturn[] {
    AgentReturn[] pending = [];
    AgentReturn[] others = [];
    foreach [string, ReturnRequest[]] [username, rs] in returnDatabase.entries() {
        Member? m = memberDatabase[username];
        foreach ReturnRequest r in rs {
            AgentReturn ar = {username, fullName: m?.fullName ?: username, memberId: m?.memberId ?: "", ...r};
            if r.status == "PENDING" {
                pending.push(ar);
            } else {
                others.push(ar);
            }
        }
    }
    pending.push(...others);
    return pending;
}

function updateReturn(string returnId, string status) returns string {
    string st = status.trim().toUpperAscii();
    if RETURN_STATUSES.indexOf(st) is () {
        return "Invalid status " + status + ". Valid: " + string:'join(", ", ...RETURN_STATUSES);
    }
    string rid = returnId.trim().toUpperAscii();
    if !RETURN_ID.isFullMatch(rid) {
        return string `${returnId} is not a valid return id: return ids are RET- followed by 4 digits, e.g. RET-2001.`;
    }
    return string `Return ${rid} updated to ${st}.`;
}
