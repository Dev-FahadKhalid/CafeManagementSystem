using System.Data;
using CafeManagementSystem.Data;
using Microsoft.Data.SqlClient;

namespace CafeManagementSystem.QA;

[TestClass]
[DoNotParallelize]
public sealed class QaWorkflowTests
{
    private const string QaDatabaseName = "CafeManagementSystem_QA_20261214";

    [TestMethod]
    public void ConnectionOverrideCannotTargetOriginalDatabase()
    {
        var originalConnection = Environment.GetEnvironmentVariable("CAFE_DB_CONNECTION");
        try
        {
            Environment.SetEnvironmentVariable(
                "CAFE_DB_CONNECTION",
                "Server=localhost;Database=CafeManagementSystem;Integrated Security=True;Encrypt=True;TrustServerCertificate=True");

            var exceptionMessage = "";
            try
            {
                using var connection = Database.OpenConnection();
            }
            catch (InvalidOperationException exception)
            {
                exceptionMessage = exception.Message;
            }
            StringAssert.Contains(exceptionMessage, QaDatabaseName);
        }
        finally
        {
            Environment.SetEnvironmentVariable("CAFE_DB_CONNECTION", originalConnection);
        }
    }

    [TestMethod]
    public void CustomerCanBeCreatedSearchedUpdatedAndDeactivated()
    {
        EnsureQaDatabase();
        int? customerId = null;
        var email = NewEmail();
        var phone = NewPhone();
        var updatedPhone = NewPhone();

        try
        {
            var created = Database.Call(
                "dbo.usp_Customer_Create",
                Database.Parameter("@FirstName", SqlDbType.NVarChar, "QA", 60),
                Database.Parameter("@LastName", SqlDbType.NVarChar, "Customer", 60),
                Database.Parameter("@Email", SqlDbType.NVarChar, email, 254),
                Database.Parameter("@PhoneNumber", SqlDbType.NVarChar, phone, 25));
            Assert.HasCount(1, created.Rows);
            customerId = Convert.ToInt32(created.Rows[0]["CustomerID"]);

            var search = Database.Call(
                "dbo.usp_Customer_Search",
                Database.Parameter("@SearchTerm", SqlDbType.NVarChar, email, 120));
            Assert.IsTrue(search.AsEnumerable().Any(row => Convert.ToInt32(row["CustomerID"]) == customerId));

            Database.Execute(
                "dbo.usp_Customer_Update",
                Database.Parameter("@CustomerID", SqlDbType.Int, customerId.Value),
                Database.Parameter("@FirstName", SqlDbType.NVarChar, "QA Updated", 60),
                Database.Parameter("@LastName", SqlDbType.NVarChar, "Customer", 60),
                Database.Parameter("@Email", SqlDbType.NVarChar, email, 254),
                Database.Parameter("@PhoneNumber", SqlDbType.NVarChar, updatedPhone, 25));

            var customer = Database.Call(
                "dbo.usp_Customer_Get",
                Database.Parameter("@CustomerID", SqlDbType.Int, customerId.Value));
            Assert.HasCount(1, customer.Rows);
            Assert.AreEqual("QA Updated", Convert.ToString(customer.Rows[0]["FirstName"]));
            Assert.AreEqual(updatedPhone, Convert.ToString(customer.Rows[0]["PhoneNumber"]));

            Database.Execute(
                "dbo.usp_Customer_Delete",
                Database.Parameter("@CustomerID", SqlDbType.Int, customerId.Value));
            var inactiveCustomer = Database.Call(
                "dbo.usp_Customer_Get",
                Database.Parameter("@CustomerID", SqlDbType.Int, customerId.Value));
            Assert.IsFalse(Convert.ToBoolean(inactiveCustomer.Rows[0]["IsActive"]));
        }
        finally
        {
            if (customerId.HasValue)
                CleanupCustomer(customerId.Value);
        }
    }

    [TestMethod]
    public void MenuItemCanBeCreatedSearchedUpdatedAndMarkedUnavailable()
    {
        EnsureQaDatabase();
        int? menuItemId = null;
        var name = NewName("QA Item");

        try
        {
            var created = Database.Call(
                "dbo.usp_MenuItem_Create",
                Database.Parameter("@ItemName", SqlDbType.NVarChar, name, 100),
                Database.Parameter("@Category", SqlDbType.NVarChar, "QA", 40),
                Database.Parameter("@Description", SqlDbType.NVarChar, "QA integration item", 300),
                Database.DecimalParameter("@Price", 1.25M, 10, 2));
            Assert.HasCount(1, created.Rows);
            menuItemId = Convert.ToInt32(created.Rows[0]["MenuItemID"]);

            var search = Database.Call(
                "dbo.usp_MenuItem_Search",
                Database.Parameter("@SearchTerm", SqlDbType.NVarChar, name, 120));
            Assert.IsTrue(search.AsEnumerable().Any(row => Convert.ToInt32(row["MenuItemID"]) == menuItemId));

            Database.Execute(
                "dbo.usp_MenuItem_Update",
                Database.Parameter("@MenuItemID", SqlDbType.Int, menuItemId.Value),
                Database.Parameter("@ItemName", SqlDbType.NVarChar, name, 100),
                Database.Parameter("@Category", SqlDbType.NVarChar, "QA Updated", 40),
                Database.Parameter("@Description", SqlDbType.NVarChar, "Updated QA item", 300),
                Database.DecimalParameter("@Price", 2.50M, 10, 2),
                Database.Parameter("@IsAvailable", SqlDbType.Bit, true));

            var item = Database.Call(
                "dbo.usp_MenuItem_Get",
                Database.Parameter("@MenuItemID", SqlDbType.Int, menuItemId.Value));
            Assert.HasCount(1, item.Rows);
            Assert.AreEqual("QA Updated", Convert.ToString(item.Rows[0]["Category"]));
            Assert.AreEqual(2.50M, Convert.ToDecimal(item.Rows[0]["Price"]));

            Database.Execute(
                "dbo.usp_MenuItem_Delete",
                Database.Parameter("@MenuItemID", SqlDbType.Int, menuItemId.Value));
            var unavailableItem = Database.Call(
                "dbo.usp_MenuItem_Get",
                Database.Parameter("@MenuItemID", SqlDbType.Int, menuItemId.Value));
            Assert.IsFalse(Convert.ToBoolean(unavailableItem.Rows[0]["IsAvailable"]));
        }
        finally
        {
            if (menuItemId.HasValue)
                CleanupMenuItem(menuItemId.Value);
        }
    }

    [TestMethod]
    public void OrderCanBeCreatedExtendedAndPaidUsingApplicationProcedures()
    {
        EnsureQaDatabase();
        int? customerId = null;
        int? menuItemId = null;
        int? orderId = null;
        var email = NewEmail();
        var name = NewName("QA Order Item");

        try
        {
            customerId = CreateCustomer(email);
            menuItemId = CreateMenuItem(name);
            var staff = Database.Query(
                "SELECT TOP (1) UserID FROM dbo.USER_ACCOUNT WHERE IsActive = 1 ORDER BY UserID;");
            Assert.IsNotEmpty(staff.Rows, "The QA database must have an active staff account.");
            var userId = Convert.ToInt32(staff.Rows[0]["UserID"]);

            var createdOrder = Database.Call(
                "dbo.usp_Order_Create",
                Database.Parameter("@CustomerID", SqlDbType.Int, customerId.Value),
                Database.Parameter("@UserID", SqlDbType.Int, userId),
                Database.Parameter("@MenuItemID", SqlDbType.Int, menuItemId.Value),
                Database.Parameter("@Quantity", SqlDbType.Int, 2));
            Assert.HasCount(1, createdOrder.Rows);
            orderId = Convert.ToInt32(createdOrder.Rows[0]["OrderID"]);
            Assert.AreEqual(2.70M, Convert.ToDecimal(createdOrder.Rows[0]["Subtotal"]));
            Assert.AreEqual(0.22M, Convert.ToDecimal(createdOrder.Rows[0]["TaxAmount"]));

            var updatedOrder = Database.Call(
                "dbo.usp_Order_AddDetail",
                Database.Parameter("@OrderID", SqlDbType.Int, orderId.Value),
                Database.Parameter("@MenuItemID", SqlDbType.Int, menuItemId.Value),
                Database.Parameter("@Quantity", SqlDbType.Int, 1));
            Assert.AreEqual(4.05M, Convert.ToDecimal(updatedOrder.Rows[0]["Subtotal"]));
            Assert.AreEqual(0.32M, Convert.ToDecimal(updatedOrder.Rows[0]["TaxAmount"]));

            var orderDetails = Database.Call(
                "dbo.usp_Order_Get",
                Database.Parameter("@OrderID", SqlDbType.Int, orderId.Value));
            Assert.HasCount(1, orderDetails.Rows);
            Assert.AreEqual(3, Convert.ToInt32(orderDetails.Rows[0]["Quantity"]));

            var total = Convert.ToDecimal(updatedOrder.Rows[0]["TotalAmount"]);
            var firstReference = NewReference();
            Database.Call(
                "dbo.usp_Payment_Record",
                Database.Parameter("@OrderID", SqlDbType.Int, orderId.Value),
                Database.DecimalParameter("@Amount", 1.00M, 12, 2),
                Database.Parameter("@PaymentMethod", SqlDbType.NVarChar, "Cash", 20),
                Database.Parameter("@ReferenceNumber", SqlDbType.NVarChar, firstReference, 80));

            var overpaymentNumber = 0;
            try
            {
                Database.Call(
                    "dbo.usp_Payment_Record",
                    Database.Parameter("@OrderID", SqlDbType.Int, orderId.Value),
                    Database.DecimalParameter("@Amount", total, 12, 2),
                    Database.Parameter("@PaymentMethod", SqlDbType.NVarChar, "Card", 20),
                    Database.Parameter("@ReferenceNumber", SqlDbType.NVarChar, NewReference(), 80));
            }
            catch (SqlException exception)
            {
                overpaymentNumber = exception.Number;
            }
            Assert.AreEqual(51033, overpaymentNumber, "The payment procedure must reject overpayment.");

            Database.Call(
                "dbo.usp_Payment_Record",
                Database.Parameter("@OrderID", SqlDbType.Int, orderId.Value),
                Database.DecimalParameter("@Amount", total - 1.00M, 12, 2),
                Database.Parameter("@PaymentMethod", SqlDbType.NVarChar, "Card", 20),
                Database.Parameter("@ReferenceNumber", SqlDbType.NVarChar, NewReference(), 80));

            var history = Database.Call(
                "dbo.usp_Payment_History",
                Database.Parameter("@OrderID", SqlDbType.Int, orderId.Value),
                Database.Parameter("@SearchTerm", SqlDbType.NVarChar, firstReference, 120));
            Assert.HasCount(1, history.Rows);
            Assert.AreEqual(1.00M, Convert.ToDecimal(history.Rows[0]["Amount"]));

            var status = Database.Query(
                "SELECT OrderStatus FROM dbo.ORDER_RECORD WHERE OrderID = @OrderID;",
                Database.Parameter("@OrderID", SqlDbType.Int, orderId.Value));
            Assert.AreEqual("Paid", Convert.ToString(status.Rows[0]["OrderStatus"]));
        }
        finally
        {
            if (orderId.HasValue)
                CleanupOrder(orderId.Value);
            if (customerId.HasValue)
                CleanupCustomer(customerId.Value);
            if (menuItemId.HasValue)
                CleanupMenuItem(menuItemId.Value);
        }
    }

    private static void EnsureQaDatabase()
    {
        using var connection = Database.OpenConnection();
        Assert.AreEqual(QaDatabaseName, connection.Database, "The integration suite must only connect to its named QA database.");
    }

    private static int CreateCustomer(string email)
    {
        var result = Database.Call(
            "dbo.usp_Customer_Create",
            Database.Parameter("@FirstName", SqlDbType.NVarChar, "QA Order", 60),
            Database.Parameter("@LastName", SqlDbType.NVarChar, "Customer", 60),
            Database.Parameter("@Email", SqlDbType.NVarChar, email, 254),
            Database.Parameter("@PhoneNumber", SqlDbType.NVarChar, null, 25));
        return Convert.ToInt32(result.Rows[0]["CustomerID"]);
    }

    private static int CreateMenuItem(string name)
    {
        var result = Database.Call(
            "dbo.usp_MenuItem_Create",
            Database.Parameter("@ItemName", SqlDbType.NVarChar, name, 100),
            Database.Parameter("@Category", SqlDbType.NVarChar, "QA", 40),
            Database.Parameter("@Description", SqlDbType.NVarChar, "QA order integration item", 300),
            Database.DecimalParameter("@Price", 1.35M, 10, 2));
        return Convert.ToInt32(result.Rows[0]["MenuItemID"]);
    }

    private static void CleanupCustomer(int customerId)
    {
        using var connection = Database.OpenConnection();
        using var command = new SqlCommand(
            "DELETE FROM dbo.CUSTOMER_STATUS_AUDIT WHERE CustomerID = @CustomerID; DELETE FROM dbo.CUSTOMER_PHONE WHERE CustomerID = @CustomerID; DELETE FROM dbo.CUSTOMER WHERE CustomerID = @CustomerID;",
            connection);
        command.Parameters.Add("@CustomerID", SqlDbType.Int).Value = customerId;
        command.ExecuteNonQuery();
    }

    private static void CleanupMenuItem(int menuItemId)
    {
        using var connection = Database.OpenConnection();
        using var command = new SqlCommand(
            "DELETE FROM dbo.MENU_ITEM_PRICE_AUDIT WHERE MenuItemID = @MenuItemID; DELETE FROM dbo.MENU_ITEM WHERE MenuItemID = @MenuItemID AND NOT EXISTS (SELECT 1 FROM dbo.ORDER_DETAIL WHERE MenuItemID = @MenuItemID);",
            connection);
        command.Parameters.Add("@MenuItemID", SqlDbType.Int).Value = menuItemId;
        command.ExecuteNonQuery();
    }

    private static void CleanupOrder(int orderId)
    {
        using var connection = Database.OpenConnection();
        using var transaction = connection.BeginTransaction();
        using var command = new SqlCommand(
            "DELETE FROM dbo.PAYMENT WHERE OrderID = @OrderID; DELETE FROM dbo.ORDER_DETAIL WHERE OrderID = @OrderID; DELETE FROM dbo.ORDER_RECORD WHERE OrderID = @OrderID; DELETE FROM dbo.PAYMENT_AUDIT WHERE OrderID = @OrderID; DELETE FROM dbo.ORDER_DETAIL_AUDIT WHERE OrderID = @OrderID;",
            connection,
            transaction);
        command.Parameters.Add("@OrderID", SqlDbType.Int).Value = orderId;
        command.ExecuteNonQuery();
        transaction.Commit();
    }

    private static string NewEmail() => $"qa-{Guid.NewGuid():N}@example.test";
    private static string NewName(string prefix) => $"{prefix} {Guid.NewGuid():N}";
    private static string NewPhone() => $"+1-{Guid.NewGuid():N}"[..25];
    private static string NewReference() => $"QA-{Guid.NewGuid():N}";
}
