using System.Data;
using System.Drawing;
using CafeManagementSystem.Data;

namespace CafeManagementSystem.UI;

internal sealed class DashboardPage : PageBase
{
    private readonly Label[] _values = new Label[5];
    private readonly Label _message = new() { Dock = DockStyle.Top, AutoSize = true, ForeColor = CafeTheme.Muted };
    private readonly DataGridView _recentOrders = CafeTheme.Grid();

    public DashboardPage() : base("Dashboard", "A live overview of today's cafe operations.")
    {
        var layout = new TableLayoutPanel { Dock = DockStyle.Fill, ColumnCount = 1, RowCount = 3 };
        layout.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        layout.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        layout.RowStyles.Add(new RowStyle(SizeType.Percent, 100));
        Content.Controls.Add(layout);

        var cards = new TableLayoutPanel { Dock = DockStyle.Top, ColumnCount = 5, RowCount = 1, Height = 122, Margin = new Padding(0, 0, 0, 18) };
        for (var index = 0; index < 5; index++)
            cards.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 20));
        var captions = new[] { "Active customers", "Available items", "Open orders", "Orders today", "Payments today" };
        for (var index = 0; index < captions.Length; index++)
        {
            var card = new Panel { Dock = DockStyle.Fill, BackColor = CafeTheme.Canvas, Margin = new Padding(0, 0, 12, 0), Padding = new Padding(14) };
            card.Controls.Add(new Label
            {
                Text = captions[index],
                AutoSize = true,
                ForeColor = CafeTheme.Muted,
                Font = new Font("Segoe UI", 9F, FontStyle.Bold),
                Location = new Point(14, 15)
            });
            _values[index] = new Label
            {
                Text = "—",
                AutoSize = true,
                ForeColor = CafeTheme.Accent,
                Font = new Font("Segoe UI", 22F, FontStyle.Bold),
                Location = new Point(14, 43)
            };
            card.Controls.Add(_values[index]);
            cards.Controls.Add(card, index, 0);
        }
        layout.Controls.Add(cards, 0, 0);
        layout.Controls.Add(_message, 0, 1);
        layout.Controls.Add(_recentOrders, 0, 2);

        var refresh = CafeTheme.Button("Refresh", true);
        refresh.Click += (_, _) => LoadData();
        Actions.Controls.Add(refresh);
        LoadData();
    }

    private void LoadData()
    {
        try
        {
            var stats = Database.Call("dbo.usp_Dashboard_Get");
            if (stats.Rows.Count == 0)
                throw new InvalidOperationException("The dashboard procedure returned no summary.");
            var row = stats.Rows[0];
            _values[0].Text = Convert.ToInt32(row["ActiveCustomers"]).ToString("N0");
            _values[1].Text = Convert.ToInt32(row["AvailableMenuItems"]).ToString("N0");
            _values[2].Text = Convert.ToInt32(row["OpenOrders"]).ToString("N0");
            _values[3].Text = Convert.ToInt32(row["OrdersToday"]).ToString("N0");
            _values[4].Text = Convert.ToDecimal(row["PaymentsToday"]).ToString("C2");

            var recent = Database.Call("dbo.usp_Order_Search", Database.Parameter("@SearchTerm", System.Data.SqlDbType.NVarChar, null, 120));
            if (recent.Rows.Count > 8)
                recent = recent.AsEnumerable().Take(8).CopyToDataTable();
            Bind(_recentOrders, recent);
            _message.Text = $"Updated {DateTime.Now:g}. Values are loaded from SQL Server.";
        }
        catch (Exception exception)
        {
            _message.Text = "Database data is unavailable. Check the connection and run the database setup scripts.";
            ShowError(exception);
        }
    }
}
