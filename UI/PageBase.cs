using System.Data;
using System.Drawing;

namespace CafeManagementSystem.UI;

internal static class CafeTheme
{
    public static readonly Color Ink = Color.FromArgb(37, 45, 54);
    public static readonly Color Muted = Color.FromArgb(105, 117, 129);
    public static readonly Color Accent = Color.FromArgb(27, 119, 105);
    public static readonly Color AccentDark = Color.FromArgb(19, 91, 82);
    public static readonly Color Canvas = Color.FromArgb(246, 248, 249);
    public static readonly Color Border = Color.FromArgb(222, 228, 231);

    public static Button Button(string text, bool primary = false)
    {
        return new Button
        {
            Text = text,
            AutoSize = true,
            MinimumSize = new Size(92, 38),
            FlatStyle = FlatStyle.Flat,
            BackColor = primary ? Accent : Color.White,
            ForeColor = primary ? Color.White : Ink,
            Font = new Font("Segoe UI", 9.5F, FontStyle.Bold),
            Padding = new Padding(12, 4, 12, 4),
            Cursor = Cursors.Hand,
            Margin = new Padding(0, 0, 8, 8)
        }.Also(button =>
        {
            button.FlatAppearance.BorderColor = primary ? Accent : Border;
            button.FlatAppearance.MouseOverBackColor = primary ? AccentDark : Canvas;
        });
    }

    public static DataGridView Grid()
    {
        return new DataGridView
        {
            Dock = DockStyle.Fill,
            BackgroundColor = Color.White,
            BorderStyle = BorderStyle.None,
            ReadOnly = true,
            AllowUserToAddRows = false,
            AllowUserToDeleteRows = false,
            AutoSizeColumnsMode = DataGridViewAutoSizeColumnsMode.Fill,
            SelectionMode = DataGridViewSelectionMode.FullRowSelect,
            MultiSelect = false,
            RowHeadersVisible = false,
            EnableHeadersVisualStyles = false,
            ColumnHeadersHeight = 42,
            RowTemplate = { Height = 34 },
            Font = new Font("Segoe UI", 9.5F),
            GridColor = Border
        }.Also(grid =>
        {
            grid.ColumnHeadersDefaultCellStyle.BackColor = Color.FromArgb(239, 243, 244);
            grid.ColumnHeadersDefaultCellStyle.ForeColor = Ink;
            grid.ColumnHeadersDefaultCellStyle.Font = new Font("Segoe UI", 9.5F, FontStyle.Bold);
            grid.DefaultCellStyle.SelectionBackColor = Color.FromArgb(221, 239, 235);
            grid.DefaultCellStyle.SelectionForeColor = Ink;
            grid.AlternatingRowsDefaultCellStyle.BackColor = Color.FromArgb(250, 251, 251);
        });
    }

    public static TextBox TextBox(string placeholder = "")
    {
        return new TextBox
        {
            PlaceholderText = placeholder,
            BorderStyle = BorderStyle.FixedSingle,
            Font = new Font("Segoe UI", 10F),
            Height = 34,
            Dock = DockStyle.Fill,
            Margin = new Padding(0, 4, 12, 12)
        };
    }

    public static Label Label(string text)
    {
        return new Label
        {
            Text = text,
            AutoSize = true,
            ForeColor = Muted,
            Font = new Font("Segoe UI", 9F, FontStyle.Bold),
            Margin = new Padding(0, 0, 0, 2)
        };
    }

    private static T Also<T>(this T control, Action<T> configure) where T : Control
    {
        configure(control);
        return control;
    }
}

internal abstract class PageBase : UserControl
{
    private readonly Label _statusMessage = new()
    {
        AutoSize = true,
        ForeColor = CafeTheme.Accent,
        Font = new Font("Segoe UI", 9.5F, FontStyle.Bold),
        Margin = new Padding(0, 0, 0, 8),
        Visible = false
    };

    protected readonly FlowLayoutPanel Actions = new()
    {
        Dock = DockStyle.Fill,
        AutoSize = true,
        WrapContents = true,
        Margin = new Padding(0)
    };

    protected PageBase(string title, string description)
    {
        Dock = DockStyle.Fill;
        BackColor = CafeTheme.Canvas;
        Padding = new Padding(28, 24, 28, 22);

        var root = new TableLayoutPanel
        {
            Dock = DockStyle.Fill,
            ColumnCount = 1,
            RowCount = 4,
            BackColor = CafeTheme.Canvas
        };
        root.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        root.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        root.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        root.RowStyles.Add(new RowStyle(SizeType.Percent, 100));
        Controls.Add(root);

        var heading = new Panel { Dock = DockStyle.Top, Height = 76, Margin = new Padding(0, 0, 0, 12) };
        heading.Controls.Add(new Label
        {
            Text = title,
            AutoSize = true,
            Font = new Font("Segoe UI", 22F, FontStyle.Bold),
            ForeColor = CafeTheme.Ink,
            Location = new Point(0, 0)
        });
        heading.Controls.Add(new Label
        {
            Text = description,
            AutoSize = true,
            Font = new Font("Segoe UI", 10F),
            ForeColor = CafeTheme.Muted,
            Location = new Point(2, 43)
        });
        root.Controls.Add(heading, 0, 0);

        var actionHost = new Panel { Dock = DockStyle.Fill, AutoSize = true, Padding = new Padding(0, 0, 0, 6) };
        actionHost.Controls.Add(Actions);
        root.Controls.Add(actionHost, 0, 1);
        root.Controls.Add(_statusMessage, 0, 2);

        var content = new Panel
        {
            Dock = DockStyle.Fill,
            BackColor = Color.White,
            Padding = new Padding(14),
            BorderStyle = BorderStyle.FixedSingle
        };
        root.Controls.Add(content, 0, 3);
        Content = content;
    }

    protected Panel Content { get; }

    protected static void Bind(DataGridView grid, DataTable data)
    {
        grid.DataSource = data;
        grid.ClearSelection();
    }

    protected static void ShowError(Exception exception)
    {
        MessageBox.Show(
            $"The operation could not be completed.\n\n{exception.Message}",
            "Cafe Management System",
            MessageBoxButtons.OK,
            MessageBoxIcon.Error);
    }

    protected void ShowInformation(string message)
    {
        _statusMessage.Text = message;
        _statusMessage.Visible = true;
    }

    protected void AddAction(string text, Action action, bool primary = false)
    {
        var button = CafeTheme.Button(text, primary);
        button.Click += (_, _) => action();
        Actions.Controls.Add(button);
    }

    protected void AddLabelledField(TableLayoutPanel layout, string labelText, Control control, int column, int row)
    {
        var host = new Panel { Dock = DockStyle.Fill, Padding = new Padding(0, 0, 12, 2), Margin = new Padding(0) };
        var fieldLayout = new TableLayoutPanel { Dock = DockStyle.Fill, RowCount = 2, ColumnCount = 1, Margin = new Padding(0) };
        fieldLayout.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        fieldLayout.RowStyles.Add(new RowStyle(SizeType.Percent, 100));
        fieldLayout.Controls.Add(CafeTheme.Label(labelText), 0, 0);
        control.Dock = DockStyle.Fill;
        fieldLayout.Controls.Add(control, 0, 1);
        host.Controls.Add(fieldLayout);
        layout.Controls.Add(host, column, row);
    }
}
