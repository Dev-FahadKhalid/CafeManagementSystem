using System.Data;
using System.Drawing;
using CafeManagementSystem.Data;

namespace CafeManagementSystem.UI;

internal sealed class OrderPage : PageBase
{
    private readonly TextBox _search = CafeTheme.TextBox("Order ID, customer, email, or status");
    private readonly ComboBox _customer = LookupCombo();
    private readonly ComboBox _item = LookupCombo();
    private readonly ComboBox _staff = LookupCombo();
    private readonly NumericUpDown _quantity = new()
    {
        Minimum = 1,
        Maximum = 1000,
        Value = 1,
        Font = new Font("Segoe UI", 10F),
        ThousandsSeparator = true
    };
    private readonly Label _estimate = new()
    {
        Text = "Estimated total: —",
        AutoSize = true,
        ForeColor = CafeTheme.Accent,
        Font = new Font("Segoe UI", 10F, FontStyle.Bold),
        Margin = new Padding(0, 8, 0, 0)
    };
    private readonly DataGridView _orders = CafeTheme.Grid();
    private readonly DataGridView _details = CafeTheme.Grid();
    private int? _selectedOrderID;

    public OrderPage() : base("Orders", "Select a customer, menu item, and quantity to create or add to an open order.")
    {
        _search.Width = 270;
        Actions.Controls.Add(_search);
        var search = CafeTheme.Button("Search");
        search.Click += (_, _) => LoadOrders();
        Actions.Controls.Add(search);
        var refresh = CafeTheme.Button("Refresh");
        refresh.Click += (_, _) => { _search.Clear(); LoadOrders(); };
        Actions.Controls.Add(refresh);
        AddAction("Create order", CreateOrder, true);
        AddAction("Add to selected order", AddItemToOrder);

        var layout = new TableLayoutPanel { Dock = DockStyle.Fill, ColumnCount = 1, RowCount = 3 };
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 115));
        layout.RowStyles.Add(new RowStyle(SizeType.Percent, 58));
        layout.RowStyles.Add(new RowStyle(SizeType.Percent, 42));
        Content.Controls.Add(layout);

        var editor = new TableLayoutPanel { Dock = DockStyle.Fill, ColumnCount = 4, RowCount = 2, Padding = new Padding(0, 0, 0, 8) };
        for (var index = 0; index < 4; index++)
            editor.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 25));
        editor.RowStyles.Add(new RowStyle(SizeType.Percent, 72));
        editor.RowStyles.Add(new RowStyle(SizeType.Percent, 28));
        AddLabelledField(editor, "Customer", _customer, 0, 0);
        AddLabelledField(editor, "Menu item", _item, 1, 0);
        AddLabelledField(editor, "Staff account", _staff, 2, 0);
        AddLabelledField(editor, "Quantity", _quantity, 3, 0);
        editor.Controls.Add(_estimate, 0, 1);
        layout.Controls.Add(editor, 0, 0);

        var orderSection = CreateGridSection("Orders", _orders);
        var detailSection = CreateGridSection("Selected order details", _details);
        layout.Controls.Add(orderSection, 0, 1);
        layout.Controls.Add(detailSection, 0, 2);

        _item.SelectedValueChanged += (_, _) => UpdateEstimate();
        _quantity.ValueChanged += (_, _) => UpdateEstimate();
        _orders.SelectionChanged += (_, _) => SelectOrder();
        LoadLookups();
        LoadOrders();
    }

    private static ComboBox LookupCombo()
    {
        return new ComboBox
        {
            DropDownStyle = ComboBoxStyle.DropDownList,
            Font = new Font("Segoe UI", 10F),
            IntegralHeight = false
        };
    }

    private static Panel CreateGridSection(string title, DataGridView grid)
    {
        var section = new TableLayoutPanel { Dock = DockStyle.Fill, ColumnCount = 1, RowCount = 2, Padding = new Padding(0, 4, 0, 4) };
        section.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        section.RowStyles.Add(new RowStyle(SizeType.Percent, 100));
        section.Controls.Add(new Label
        {
            Text = title,
            AutoSize = true,
            ForeColor = CafeTheme.Ink,
            Font = new Font("Segoe UI", 10F, FontStyle.Bold),
            Padding = new Padding(0, 3, 0, 5)
        }, 0, 0);
        section.Controls.Add(grid, 0, 1);
        return new Panel { Dock = DockStyle.Fill, Padding = new Padding(0), Controls = { section } };
    }

    private void LoadLookups()
    {
        try
        {
            _customer.DataSource = Database.Query(
                "SELECT CustomerID, CONCAT(FirstName, N' ', LastName, N' — ', Email) AS DisplayName FROM dbo.CUSTOMER WHERE IsActive = 1 ORDER BY LastName, FirstName;");
            _customer.DisplayMember = "DisplayName";
            _customer.ValueMember = "CustomerID";
            _item.DataSource = Database.Query(
                "SELECT MenuItemID, CONCAT(ItemName, N' — Rs', CONVERT(VARCHAR(20), Price)) AS DisplayName, Price FROM dbo.MENU_ITEM WHERE IsAvailable = 1 ORDER BY Category, ItemName;");
            _item.DisplayMember = "DisplayName";
            _item.ValueMember = "MenuItemID";
            _staff.DataSource = Database.Query(
                "SELECT UserID, DisplayName FROM dbo.USER_ACCOUNT WHERE IsActive = 1 ORDER BY DisplayName;");
            _staff.DisplayMember = "DisplayName";
            _staff.ValueMember = "UserID";
            UpdateEstimate();
        }
        catch (Exception exception)
        {
            ShowError(exception);
        }
    }

    private void UpdateEstimate()
    {
        if (_item.SelectedItem is DataRowView row)
        {
            var subtotal = Convert.ToDecimal(row["Price"]) * _quantity.Value;
            var tax = Math.Round(subtotal * 0.08M, 2, MidpointRounding.AwayFromZero);
            _estimate.Text = $"Estimated total (8% tax): {(subtotal + tax):C2}";
        }
        else
        {
            _estimate.Text = "Estimated total: —";
        }
    }

    private void LoadOrders()
    {
        try
        {
            var data = Database.Call("dbo.usp_Order_Search",
                Database.Parameter("@SearchTerm", SqlDbType.NVarChar, string.IsNullOrWhiteSpace(_search.Text) ? null : _search.Text.Trim(), 120));
            _selectedOrderID = null;
            _details.DataSource = null;
            Bind(_orders, data);
        }
        catch (Exception exception)
        {
            ShowError(exception);
        }
    }

    private void SelectOrder()
    {
        if (_orders.SelectedRows.Count == 0 || _orders.CurrentRow?.DataBoundItem is not DataRowView row)
        {
            _selectedOrderID = null;
            _details.DataSource = null;
            return;
        }
        _selectedOrderID = Convert.ToInt32(row["OrderID"]);
        try
        {
            var details = Database.Call("dbo.usp_Order_Get",
                Database.Parameter("@OrderID", SqlDbType.Int, _selectedOrderID.Value));
            Bind(_details, details);
            foreach (var columnName in new[] { "CustomerID", "CustomerName", "OrderDate", "OrderStatus", "Subtotal", "TaxAmount", "TotalAmount", "OrderDetailID", "MenuItemID" })
            {
                if (_details.Columns.Contains(columnName) && _details.Columns[columnName] is { } column)
                    column.Visible = false;
            }
        }
        catch (Exception exception)
        {
            ShowError(exception);
        }
    }

    private bool HasLookups()
    {
        if (_customer.SelectedValue is null || _item.SelectedValue is null || _staff.SelectedValue is null)
        {
            ShowInformation("Active customers, staff accounts, and available menu items are required before creating an order.");
            return false;
        }
        return true;
    }

    private void CreateOrder()
    {
        if (!HasLookups()) return;
        try
        {
            var result = Database.Call("dbo.usp_Order_Create",
                Database.Parameter("@CustomerID", SqlDbType.Int, Convert.ToInt32(_customer.SelectedValue)),
                Database.Parameter("@UserID", SqlDbType.Int, Convert.ToInt32(_staff.SelectedValue)),
                Database.Parameter("@MenuItemID", SqlDbType.Int, Convert.ToInt32(_item.SelectedValue)),
                Database.Parameter("@Quantity", SqlDbType.Int, Convert.ToInt32(_quantity.Value)));
            if (result.Rows.Count == 0)
                throw new InvalidOperationException("The order procedure did not return the saved order.");
            var row = result.Rows[0];
            ShowInformation($"Order #{row["OrderID"]} created. Total: {Convert.ToDecimal(row["TotalAmount"]):C2}.");
            LoadOrders();
        }
        catch (Exception exception)
        {
            ShowError(exception);
        }
    }

    private void AddItemToOrder()
    {
        if (!_selectedOrderID.HasValue) { ShowInformation("Select an open order first."); return; }
        if (!HasLookups()) return;
        if (_orders.CurrentRow?.DataBoundItem is DataRowView order && Convert.ToString(order["OrderStatus"]) != "Open")
        {
            ShowInformation("Items can only be added to an open order.");
            return;
        }
        try
        {
            var result = Database.Call("dbo.usp_Order_AddDetail",
                Database.Parameter("@OrderID", SqlDbType.Int, _selectedOrderID.Value),
                Database.Parameter("@MenuItemID", SqlDbType.Int, Convert.ToInt32(_item.SelectedValue)),
                Database.Parameter("@Quantity", SqlDbType.Int, Convert.ToInt32(_quantity.Value)));
            ShowInformation($"Order updated. New total: {Convert.ToDecimal(result.Rows[0]["TotalAmount"]):C2}.");
            var orderID = _selectedOrderID.Value;
            LoadOrders();
            foreach (DataGridViewRow gridRow in _orders.Rows)
            {
                if (Convert.ToInt32(gridRow.Cells["OrderID"].Value) == orderID)
                {
                    gridRow.Selected = true;
                    _orders.CurrentCell = gridRow.Cells[0];
                    break;
                }
            }
        }
        catch (Exception exception)
        {
            ShowError(exception);
        }
    }
}
