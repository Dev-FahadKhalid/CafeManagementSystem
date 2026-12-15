using System.Data;
using CafeManagementSystem.Data;

namespace CafeManagementSystem.UI;

internal sealed class MenuPage : PageBase
{
    private readonly TextBox _search = CafeTheme.TextBox("Item name, category, or description");
    private readonly TextBox _name = CafeTheme.TextBox();
    private readonly TextBox _category = CafeTheme.TextBox();
    private readonly TextBox _description = CafeTheme.TextBox();
    private readonly NumericUpDown _price = new()
    {
        DecimalPlaces = 2,
        Minimum = 0.01M,
        Maximum = 100000M,
        Increment = 0.25M,
        Font = new System.Drawing.Font("Segoe UI", 10F),
        ThousandsSeparator = true
    };
    private readonly CheckBox _available = new() { Text = "Available for ordering", Checked = true, AutoSize = true };
    private readonly DataGridView _grid = CafeTheme.Grid();
    private int? _selectedMenuItemID;

    public MenuPage() : base("Menu management", "Maintain prices and availability. Removing an item marks it unavailable without changing historical order lines.")
    {
        var searchButton = CafeTheme.Button("Search");
        searchButton.Click += (_, _) => LoadItems();
        var refreshButton = CafeTheme.Button("Refresh");
        refreshButton.Click += (_, _) => { _search.Clear(); LoadItems(); };
        Actions.Controls.Add(_search);
        _search.Width = 280;
        Actions.Controls.Add(searchButton);
        Actions.Controls.Add(refreshButton);
        AddAction("Add item", AddItem, true);
        AddAction("Update selected", UpdateItem);
        AddAction("Delete selected", DeleteItem);
        AddAction("Clear", ClearFields);

        var layout = new TableLayoutPanel { Dock = DockStyle.Fill, ColumnCount = 1, RowCount = 2 };
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 158));
        layout.RowStyles.Add(new RowStyle(SizeType.Percent, 100));
        Content.Controls.Add(layout);

        var fields = new TableLayoutPanel { Dock = DockStyle.Fill, ColumnCount = 2, RowCount = 3, Padding = new Padding(0, 0, 0, 8) };
        fields.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 50));
        fields.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 50));
        fields.RowStyles.Add(new RowStyle(SizeType.Percent, 42));
        fields.RowStyles.Add(new RowStyle(SizeType.Percent, 42));
        fields.RowStyles.Add(new RowStyle(SizeType.Percent, 16));
        AddLabelledField(fields, "Item name", _name, 0, 0);
        AddLabelledField(fields, "Category", _category, 1, 0);
        AddLabelledField(fields, "Description (optional)", _description, 0, 1);
        AddLabelledField(fields, "Price", _price, 1, 1);
        _available.Margin = new Padding(2, 5, 0, 0);
        fields.Controls.Add(_available, 0, 2);
        layout.Controls.Add(fields, 0, 0);
        layout.Controls.Add(_grid, 0, 1);
        _grid.SelectionChanged += (_, _) => SelectItem();
        LoadItems();
    }

    private void LoadItems()
    {
        try
        {
            var data = Database.Call("dbo.usp_MenuItem_Search",
                Database.Parameter("@SearchTerm", SqlDbType.NVarChar, string.IsNullOrWhiteSpace(_search.Text) ? null : _search.Text.Trim(), 120));
            _selectedMenuItemID = null;
            Bind(_grid, data);
        }
        catch (Exception exception)
        {
            ShowError(exception);
        }
    }

    private void SelectItem()
    {
        if (_grid.SelectedRows.Count == 0 || _grid.CurrentRow?.DataBoundItem is not DataRowView row)
            return;
        _selectedMenuItemID = Convert.ToInt32(row["MenuItemID"]);
        _name.Text = Convert.ToString(row["ItemName"]) ?? "";
        _category.Text = Convert.ToString(row["Category"]) ?? "";
        _description.Text = row["Description"] is DBNull ? "" : Convert.ToString(row["Description"]) ?? "";
        _price.Value = Math.Clamp(Convert.ToDecimal(row["Price"]), _price.Minimum, _price.Maximum);
        _available.Checked = Convert.ToBoolean(row["IsAvailable"]);
    }

    private bool ValidateFields()
    {
        if (string.IsNullOrWhiteSpace(_name.Text) || string.IsNullOrWhiteSpace(_category.Text) || _price.Value <= 0)
        {
            ShowInformation("Enter an item name, category, and positive price.");
            return false;
        }
        return true;
    }

    private void AddItem()
    {
        if (!ValidateFields()) return;
        try
        {
            Database.Call("dbo.usp_MenuItem_Create",
                Database.Parameter("@ItemName", SqlDbType.NVarChar, _name.Text.Trim(), 100),
                Database.Parameter("@Category", SqlDbType.NVarChar, _category.Text.Trim(), 40),
                Database.Parameter("@Description", SqlDbType.NVarChar, string.IsNullOrWhiteSpace(_description.Text) ? null : _description.Text.Trim(), 300),
                Database.DecimalParameter("@Price", _price.Value, 10, 2));
            ShowInformation("Menu item added.");
            LoadItems();
            ClearFields();
        }
        catch (Exception exception)
        {
            ShowError(exception);
        }
    }

    private void UpdateItem()
    {
        if (!_selectedMenuItemID.HasValue) { ShowInformation("Select a menu item to update."); return; }
        if (!ValidateFields()) return;
        try
        {
            Database.Execute("dbo.usp_MenuItem_Update",
                Database.Parameter("@MenuItemID", SqlDbType.Int, _selectedMenuItemID.Value),
                Database.Parameter("@ItemName", SqlDbType.NVarChar, _name.Text.Trim(), 100),
                Database.Parameter("@Category", SqlDbType.NVarChar, _category.Text.Trim(), 40),
                Database.Parameter("@Description", SqlDbType.NVarChar, string.IsNullOrWhiteSpace(_description.Text) ? null : _description.Text.Trim(), 300),
                Database.DecimalParameter("@Price", _price.Value, 10, 2),
                Database.Parameter("@IsAvailable", SqlDbType.Bit, _available.Checked));
            ShowInformation("Menu item updated.");
            LoadItems();
        }
        catch (Exception exception)
        {
            ShowError(exception);
        }
    }

    private void DeleteItem()
    {
        if (!_selectedMenuItemID.HasValue) { ShowInformation("Select a menu item to make unavailable."); return; }
        if (MessageBox.Show("Mark this item unavailable? Historical order lines will be preserved.", "Confirm removal",
                MessageBoxButtons.YesNo, MessageBoxIcon.Question) != DialogResult.Yes)
            return;
        try
        {
            Database.Execute("dbo.usp_MenuItem_Delete", Database.Parameter("@MenuItemID", SqlDbType.Int, _selectedMenuItemID.Value));
            ShowInformation("Menu item is now unavailable.");
            LoadItems();
            ClearFields();
        }
        catch (Exception exception)
        {
            ShowError(exception);
        }
    }

    private void ClearFields()
    {
        _selectedMenuItemID = null;
        _grid.ClearSelection();
        _name.Clear();
        _category.Clear();
        _description.Clear();
        _price.Value = _price.Minimum;
        _available.Checked = true;
    }
}
