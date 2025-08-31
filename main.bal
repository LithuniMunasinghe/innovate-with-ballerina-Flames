import ballerinax/mysql;
import ballerina/http;
import ballerina/log;

// Define DB client
mysql:Client donationDB = check new (user = "root", 
    password = "Reshana@2004", 
    database = "donation_db",
    host = "localhost",
    port = 3306);

// Donation item type
type DonationItem record {
    int id?;
    string donorName;
    string itemName;
    string campus;
    string category;
    string status;
    string? requestedBy;
};

// HTTP service
service /donation on new http:Listener(8080) {

    // Health check
    resource function get ping() returns string {
        return "Donation service with MySQL is running!";
    }

    // Add donation
    resource function post add(http:Request req) returns json|error {
        DonationItem newItem = check req.getJsonPayload().cloneWithType();

        _ = check donationDB->execute(
            `INSERT INTO donations(donorName, itemName, campus, category, status) 
             VALUES (${newItem.donorName}, ${newItem.itemName}, ${newItem.campus}, 
                     ${newItem.category}, 'available')`);

        return { message: "Donation added successfully!" };
    }

    // View all donations (with optional sorting & filtering)
    resource function get all(http:Request req) returns DonationItem[]|error {
        string filterCampus = req.getQueryParamValue("campus") ?: "";
        string filterCategory = req.getQueryParamValue("category") ?: "";
        string filterStatus = req.getQueryParamValue("status") ?: "";
        string sortBy = req.getQueryParamValue("sortBy") ?: "id"; 
        string sortOrder = req.getQueryParamValue("order") ?: "ASC";

        // Build query dynamically
        string query = "SELECT * FROM donations WHERE 1=1";
        if filterCampus != "" {
            query += " AND LOWER(campus) = LOWER('" + filterCampus + "')";
        }
        if filterCategory != "" {
            query += " AND LOWER(category) = LOWER('" + filterCategory + "')";
        }
        if filterStatus != "" {
            query += " AND LOWER(status) = LOWER('" + filterStatus + "')";
        }
        query += " ORDER BY " + sortBy + " " + sortOrder;

        stream<DonationItem, error?> resultStream = donationDB->query(query);

        DonationItem[] results = [];
        check from DonationItem d in resultStream
            do {
                results.push(d);
            };

        return results;
    }

    // Request an item
    resource function post request(http:Request req) returns json|error {
        json payload = check req.getJsonPayload();
        string itemName = <string>payload.itemName;
        string requester = <string>payload.requestedBy;

        _ = check donationDB->execute(
            `UPDATE donations SET requestedBy = ${requester}, status = 'requested'
             WHERE itemName = ${itemName} AND requestedBy IS NULL`);

        return { message: "Item requested (if available)." };
    }

    // View requested items
    resource function get requested() returns DonationItem[]|error {
        stream<DonationItem, error?> resultStream = donationDB->query(
            `SELECT * FROM donations WHERE status = 'requested'`);

        DonationItem[] requestedItems = [];
        check from DonationItem d in resultStream
            do {
                requestedItems.push(d);
            };

        return requestedItems;
    }

    // Update item status
    resource function post updateStatus(http:Request req) returns json|error {
        json payload = check req.getJsonPayload();
        string itemName = <string>payload.itemName;
        string newStatus = <string>payload.status;

        _ = check donationDB->execute(
            `UPDATE donations SET status = ${newStatus} WHERE itemName = ${itemName}`);

        return { message: "Status updated if item exists." };
    }

    // Delete an item
    resource function post delete(http:Request req) returns json|error {
        json payload = check req.getJsonPayload();
        string itemName = <string>payload.itemName;

        _ = check donationDB->execute(
            `DELETE FROM donations WHERE itemName = ${itemName}`);

        return { message: "Item deleted (if existed)." };
    }
}
