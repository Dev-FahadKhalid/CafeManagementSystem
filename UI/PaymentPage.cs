using System.Data;
using System.Drawing;
using CafeManagementSystem.Data;

namespace CafeManagementSystem.UI;

internal sealed class PaymentPage : PageBase
{
    private readonly TextBox _search = CafeTheme.TextBox("Payment, order, customer, method, or reference");
    private readonly ComboBox _order = new()
    {
        DropDownStyle = ComboBoxStyle.DropDownList,
        Font = new Font("Segoe UI", 10F),
        IntegralHeight = false
    };
    private readonly NumericUpDown _amount = new()
    {
        DecimalPlaces = 2,
        Minimum = 0.01M,
        Maximum = 9999999999.99M,
        Increment = 1M,
        ThousandsSeparator = true,
        Font = new Font("Segoe UI", 10F)
    };
    private readonly ComboBox _method = new()
    {
        DropDownStyle = ComboBoxStyle.DropDownList,
        Font = new Font("Segoe UI", 10F)
    };
    private readonly TextBox _reference = CafeTheme.TextBox("Optional receipt/reference");
    private readonly Label _balance = new()
    {
        Text = "Outstanding balance: —",
        AutoSize = true,
        ForeColor = CafeTheme.Accent,
        Font = new Font("Segoe UI", 10F, FontStyle.Bold),
        Margin = new Padding(0, 8, 0, 0)
    };
    private readonly DataGridView _grid = CafeTheme.Grid();

    public PaymentPage() : base("Payments", "Record payments against outstanding orders and review transaction history.")
    {
        _search.Width = 300;
        Actions.Controls.Add(_search);
        var search = CafeTheme.Button("Search");
        search.Click += (_, _) => LoadPayments();
        Actions.Controls.Add(search);
        var refresh = CafeTheme.Button("Refresh");
        refresh.Click += (_, _) => { _search.Clear(); LoadOrders(); LoadPayments(); };
        Actions.Controls.Add(refresh);
        AddAction("Record payment", RecordPayment, true);

        var layout = new TableLayoutPanel { Dock = DockStyle.Fill, ColumnCount = 1, RowCount = 2 };
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 115));
        layout.RowStyles.Add(new RowStyle(SizeType.Percent, 100));
        Content.Controls.Add(layout);

        var fields = new TableLayoutPanel { Dock = DockStyle.Fill, ColumnCount = 4, RowCount = 2, Padding = new Padding(0, 0, 0, 8) };
        for (var index = 0; index < 4; index++)
            fields.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 25));
        fields.RowStyles.Add(new RowStyle(SizeType.Percent, 70));
        fields.RowStyles.Add(new RowStyle(SizeType.Percent, 30));
        AddLabelledField(fields, "Order with balance", _order, 0, 0);
        AddLabelledField(fields, "Payment amount", _amount, 1, 0);
        AddLabelledField(fields, "Payment method", _method, 2, 0);
        AddLabelledField(fields, "Reference (optional)", _reference, 3, 0);
        fields.Controls.Add(_balance, 0, 1);
        layout.Controls.Add(fields, 0, 0);
        layout.Controls.Add(_grid, 0, 1);

        _method.Items.AddRange(new object[] { "Cash", "Card", "Mobile", "Other" });
        _method.SelectedIndex = 0;
        _order.SelectedValueChanged += (_, _) => UpdateBalance();
        LoadOrders();
        LoadPayments();
    }

    private void LoadOrders()
    {
        try
        {
            var data = Database.Query(
                "SELECT o.OrderID, CONCAT(N'#', o.OrderID, N' — ', c.FirstName, N' ', c.LastName, N' — due Rs', CONVERT(VARCHAR(30), o.TotalAmount - COALESCE(p.AmountPaid, 0))) AS DisplayName, CONVERT(DECIMAL(12,2), o.TotalAmount - COALESCE(p.AmountPaid, 0)) AS BalanceDue " +
                "FROM dbo.ORDER_RECORD o JOIN dbo.CUSTOMER c ON c.CustomerID = o.CustomerID " +
                "OUTER APPLY (SELECT SUM(Amount) AS AmountPaid FROM dbo.PAYMENT WHERE OrderID = o.OrderID) p " +
                "WHERE o.OrderStatus <> N'Cancelled' AND o.TotalAmount > COALESCE(p.AmountPaid, 0) ORDER BY o.OrderDate DESC;");
            _order.DataSource = data;
            _order.DisplayMember = "DisplayName";
            _order.ValueMember = "OrderID";
            UpdateBalance();
        }
        catch (Exception exception)
        {
            ShowError(exception);
        }
    }

    private void UpdateBalance()
    {
        if (_order.SelectedItem is DataRowView row)
            _balance.Text = $"Outstanding balance: {Convert.ToDecimal(row["BalanceDue"]):C2}";
        else
            _balance.Text = "No orders have an outstanding balance.";
    }

    private void LoadPayments()
    {
        try
        {
            var data = Database.Call("dbo.usp_Payment_History",
                Database.Parameter("@OrderID", SqlDbType.Int, null),
                Database.Parameter("@SearchTerm", SqlDbType.NVarChar, string.IsNullOrWhiteSpace(_search.Text) ? null : _search.Text.Trim(), 120));
            Bind(_grid, data);
        }
        catch (Exception exception)
        {
            ShowError(exception);
        }
    }

    private void RecordPayment()
    {
        if (_order.SelectedItem is not DataRowView row)
        {
            ShowInformation("Select an order with an outstanding balance.");
            return;
        }
        if (_method.SelectedItem is null || _amount.Value <= 0)
        {
            ShowInformation("Enter a positive amount and choose a payment method.");
            return;
        }
        var orderID = Convert.ToInt32(row["OrderID"]);
        var balance = Convert.ToDecimal(row["BalanceDue"]);
        if (_amount.Value > balance)
        {
            ShowInformation($"Payment cannot exceed the outstanding balance of {balance:C2}.");
            return;
        }
        try
        {
            Database.Call("dbo.usp_Payment_Record",
                Database.Parameter("@OrderID", SqlDbType.Int, orderID),
                Database.DecimalParameter("@Amount", _amount.Value, 12, 2),
                Database.Parameter("@PaymentMethod", SqlDbType.NVarChar, Convert.ToString(_method.SelectedItem), 20),
                Database.Parameter("@ReferenceNumber", SqlDbType.NVarChar, string.IsNullOrWhiteSpace(_reference.Text) ? null : _reference.Text.Trim(), 80));
            ShowInformation("Payment recorded.");
            _amount.Value = 0.01M;
            _reference.Clear();
            LoadOrders();
            LoadPayments();
        }
        catch (Exception exception)
        {
            ShowError(exception);
        }
    }
}
