using System.Data;
using CafeManagementSystem.Data;

namespace CafeManagementSystem.UI;

internal sealed class CustomerPage : PageBase
{
    private readonly TextBox _search = CafeTheme.TextBox("Name, email, or phone");
    private readonly TextBox _firstName = CafeTheme.TextBox();
    private readonly TextBox _lastName = CafeTheme.TextBox();
    private readonly TextBox _email = CafeTheme.TextBox();
    private readonly TextBox _phone = CafeTheme.TextBox();
    private readonly DataGridView _grid = CafeTheme.Grid();
    private int? _selectedCustomerID;

    public CustomerPage() : base("Customers", "Create and maintain customer profiles. Delete keeps historical orders by deactivating the profile.")
    {
        var searchButton = CafeTheme.Button("Search");
        searchButton.Click += (_, _) => LoadCustomers();
        var refreshButton = CafeTheme.Button("Refresh");
        refreshButton.Click += (_, _) => { _search.Clear(); LoadCustomers(); };
        Actions.Controls.Add(_search);
        _search.Width = 250;
        Actions.Controls.Add(searchButton);
        Actions.Controls.Add(refreshButton);
        AddAction("Add customer", AddCustomer, true);
        AddAction("Update selected", UpdateCustomer);
        AddAction("Delete selected", DeleteCustomer);
        AddAction("Clear", ClearFields);

        var layout = new TableLayoutPanel { Dock = DockStyle.Fill, ColumnCount = 1, RowCount = 2 };
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 132));
        layout.RowStyles.Add(new RowStyle(SizeType.Percent, 100));
        Content.Controls.Add(layout);

        var fields = new TableLayoutPanel { Dock = DockStyle.Fill, ColumnCount = 2, RowCount = 2, Padding = new Padding(0, 0, 0, 8) };
        fields.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 50));
        fields.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 50));
        fields.RowStyles.Add(new RowStyle(SizeType.Percent, 50));
        fields.RowStyles.Add(new RowStyle(SizeType.Percent, 50));
        AddLabelledField(fields, "First name", _firstName, 0, 0);
        AddLabelledField(fields, "Last name", _lastName, 1, 0);
        AddLabelledField(fields, "Email", _email, 0, 1);
        AddLabelledField(fields, "Phone (optional)", _phone, 1, 1);
        layout.Controls.Add(fields, 0, 0);
        layout.Controls.Add(_grid, 0, 1);
        _grid.SelectionChanged += (_, _) => SelectCustomer();
        LoadCustomers();
    }

    private void LoadCustomers()
    {
        try
        {
            var data = Database.Call("dbo.usp_Customer_Search",
                Database.Parameter("@SearchTerm", SqlDbType.NVarChar, string.IsNullOrWhiteSpace(_search.Text) ? null : _search.Text.Trim(), 120));
            Bind(_grid, data);
            _selectedCustomerID = null;
        }
        catch (Exception exception)
        {
            ShowError(exception);
        }
    }

    private void SelectCustomer()
    {
        if (_grid.SelectedRows.Count == 0 || _grid.CurrentRow?.DataBoundItem is not DataRowView row)
            return;
        _selectedCustomerID = Convert.ToInt32(row["CustomerID"]);
        _firstName.Text = Convert.ToString(row["FirstName"]) ?? "";
        _lastName.Text = Convert.ToString(row["LastName"]) ?? "";
        _email.Text = Convert.ToString(row["Email"]) ?? "";
        _phone.Text = row["PhoneNumber"] is DBNull ? "" : Convert.ToString(row["PhoneNumber"]) ?? "";
    }

    private bool ValidateFields()
    {
        if (string.IsNullOrWhiteSpace(_firstName.Text) || string.IsNullOrWhiteSpace(_lastName.Text) ||
            string.IsNullOrWhiteSpace(_email.Text) || !_email.Text.Contains('@'))
        {
            ShowInformation("Enter a first name, last name, and valid email address.");
            return false;
        }
        return true;
    }

    private void AddCustomer()
    {
        if (!ValidateFields()) return;
        try
        {
            Database.Call("dbo.usp_Customer_Create",
                Database.Parameter("@FirstName", SqlDbType.NVarChar, _firstName.Text.Trim(), 60),
                Database.Parameter("@LastName", SqlDbType.NVarChar, _lastName.Text.Trim(), 60),
                Database.Parameter("@Email", SqlDbType.NVarChar, _email.Text.Trim(), 254),
                Database.Parameter("@PhoneNumber", SqlDbType.NVarChar, string.IsNullOrWhiteSpace(_phone.Text) ? null : _phone.Text.Trim(), 25));
            ShowInformation("Customer added.");
            LoadCustomers();
            ClearFields();
        }
        catch (Exception exception)
        {
            ShowError(exception);
        }
    }

    private void UpdateCustomer()
    {
        if (!_selectedCustomerID.HasValue) { ShowInformation("Select a customer to update."); return; }
        if (!ValidateFields()) return;
        try
        {
            Database.Execute("dbo.usp_Customer_Update",
                Database.Parameter("@CustomerID", SqlDbType.Int, _selectedCustomerID.Value),
                Database.Parameter("@FirstName", SqlDbType.NVarChar, _firstName.Text.Trim(), 60),
                Database.Parameter("@LastName", SqlDbType.NVarChar, _lastName.Text.Trim(), 60),
                Database.Parameter("@Email", SqlDbType.NVarChar, _email.Text.Trim(), 254),
                Database.Parameter("@PhoneNumber", SqlDbType.NVarChar, string.IsNullOrWhiteSpace(_phone.Text) ? null : _phone.Text.Trim(), 25));
            ShowInformation("Customer updated.");
            LoadCustomers();
        }
        catch (Exception exception)
        {
            ShowError(exception);
        }
    }

    private void DeleteCustomer()
    {
        if (!_selectedCustomerID.HasValue) { ShowInformation("Select a customer to deactivate."); return; }
        if (MessageBox.Show("Deactivate this customer? Existing order history will be preserved.", "Confirm deactivation",
                MessageBoxButtons.YesNo, MessageBoxIcon.Question) != DialogResult.Yes)
            return;
        try
        {
            Database.Execute("dbo.usp_Customer_Delete", Database.Parameter("@CustomerID", SqlDbType.Int, _selectedCustomerID.Value));
            ShowInformation("Customer deactivated.");
            LoadCustomers();
            ClearFields();
        }
        catch (Exception exception)
        {
            ShowError(exception);
        }
    }

    private void ClearFields()
    {
        _selectedCustomerID = null;
        _grid.ClearSelection();
        _firstName.Clear();
        _lastName.Clear();
        _email.Clear();
        _phone.Clear();
    }
}
