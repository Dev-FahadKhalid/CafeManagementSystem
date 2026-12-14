using System.Drawing;
using CafeManagementSystem.Data;

namespace CafeManagementSystem.UI;

internal sealed class MainForm : Form
{
    private readonly Panel _pageHost = new() { Dock = DockStyle.Fill };
    private readonly Label _connectionStatus = new() { AutoSize = true, Padding = new Padding(12, 8, 8, 8) };

    public MainForm()
    {
        Text = "Cafe Management System";
        StartPosition = FormStartPosition.CenterScreen;
        MinimumSize = new Size(1080, 700);
        Size = new Size(1380, 860);
        BackColor = CafeTheme.Canvas;
        Font = new Font("Segoe UI", 9.5F);

        var shell = new TableLayoutPanel
        {
            Dock = DockStyle.Fill,
            ColumnCount = 2,
            RowCount = 1,
            BackColor = CafeTheme.Canvas
        };
        shell.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 224));
        shell.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
        Controls.Add(shell);

        var sidebar = new Panel { Dock = DockStyle.Fill, BackColor = Color.FromArgb(31, 43, 48), Padding = new Padding(16, 20, 16, 16) };
        shell.Controls.Add(sidebar, 0, 0);
        var brand = new Label
        {
            Text = "BREW & BEAN",
            ForeColor = Color.White,
            Font = new Font("Segoe UI", 15F, FontStyle.Bold),
            AutoSize = true,
            Location = new Point(14, 14)
        };
        sidebar.Controls.Add(brand);
        sidebar.Controls.Add(new Label
        {
            Text = "CAFE OPERATIONS",
            ForeColor = Color.FromArgb(169, 185, 184),
            Font = new Font("Segoe UI", 8F, FontStyle.Bold),
            AutoSize = true,
            Location = new Point(16, 44)
        });

        var navigation = new FlowLayoutPanel
        {
            Location = new Point(0, 94),
            Width = 192,
            Height = 355,
            FlowDirection = FlowDirection.TopDown,
            WrapContents = false,
            BackColor = Color.Transparent
        };
        sidebar.Controls.Add(navigation);
        AddNavigation(navigation, "Dashboard", () => ShowPage(new DashboardPage()));
        AddNavigation(navigation, "Customers", () => ShowPage(new CustomerPage()));
        AddNavigation(navigation, "Menu", () => ShowPage(new MenuPage()));
        AddNavigation(navigation, "Orders", () => ShowPage(new OrderPage()));
        AddNavigation(navigation, "Payments", () => ShowPage(new PaymentPage()));
        _connectionStatus.Location = new Point(12, 488);
        _connectionStatus.ForeColor = Color.FromArgb(169, 185, 184);
        _connectionStatus.MaximumSize = new Size(192, 0);
        _connectionStatus.Text = "Checking database...";
        sidebar.Controls.Add(_connectionStatus);

        shell.Controls.Add(_pageHost, 1, 0);
        ShowPage(new DashboardPage());
        CheckConnection();
    }

    private static void AddNavigation(FlowLayoutPanel panel, string text, Action onClick)
    {
        var button = new Button
        {
            Text = text,
            Width = 190,
            Height = 45,
            TextAlign = ContentAlignment.MiddleLeft,
            Padding = new Padding(14, 0, 0, 0),
            FlatStyle = FlatStyle.Flat,
            BackColor = Color.FromArgb(31, 43, 48),
            ForeColor = Color.FromArgb(232, 238, 237),
            Font = new Font("Segoe UI", 10F, FontStyle.Bold),
            Cursor = Cursors.Hand,
            Margin = new Padding(0, 0, 0, 5)
        };
        button.FlatAppearance.BorderSize = 0;
        button.FlatAppearance.MouseOverBackColor = CafeTheme.AccentDark;
        button.Click += (_, _) => onClick();
        panel.Controls.Add(button);
    }

    private void ShowPage(UserControl page)
    {
        while (_pageHost.Controls.Count > 0)
        {
            var oldPage = _pageHost.Controls[0];
            _pageHost.Controls.RemoveAt(0);
            oldPage.Dispose();
        }
        _pageHost.Controls.Add(page);
    }

    private void CheckConnection()
    {
        try
        {
            Database.TestConnection();
            _connectionStatus.Text = "●  Database connected";
            _connectionStatus.ForeColor = Color.FromArgb(143, 220, 184);
        }
        catch (Exception exception)
        {
            _connectionStatus.Text = "●  Database unavailable";
            _connectionStatus.ForeColor = Color.FromArgb(255, 174, 160);
            _connectionStatus.AccessibleDescription = exception.Message;
        }
    }
}
