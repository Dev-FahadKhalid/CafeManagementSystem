using System.Data;
using Microsoft.Data.SqlClient;

namespace CafeManagementSystem.Data;

internal static class Database
{
    private const string QaDatabaseName = "CafeManagementSystem_QA_20261214";

    private static readonly string DefaultConnectionString = new SqlConnectionStringBuilder
    {
        DataSource = "localhost",
        InitialCatalog = QaDatabaseName,
        IntegratedSecurity = true,
        Encrypt = true,
        TrustServerCertificate = true,
        ConnectTimeout = 5,
        ApplicationName = "CafeManagementSystem QA"
    }.ConnectionString;

    public static SqlConnection OpenConnection()
    {
        var configuredConnectionString = Environment.GetEnvironmentVariable("CAFE_DB_CONNECTION");
        var connectionString = string.IsNullOrWhiteSpace(configuredConnectionString)
            ? DefaultConnectionString
            : ValidateQaConnectionString(configuredConnectionString);
        var connection = new SqlConnection(connectionString);
        try
        {
            connection.Open();
            return connection;
        }
        catch
        {
            connection.Dispose();
            throw;
        }
    }

    private static string ValidateQaConnectionString(string connectionString)
    {
        var builder = new SqlConnectionStringBuilder(connectionString);
        if (!string.Equals(builder.InitialCatalog, QaDatabaseName, StringComparison.OrdinalIgnoreCase))
            throw new InvalidOperationException($"CAFE_DB_CONNECTION must explicitly target {QaDatabaseName}.");
        if (builder.UserInstance || !string.IsNullOrWhiteSpace(builder.AttachDBFilename))
            throw new InvalidOperationException("CAFE_DB_CONNECTION cannot attach a database file or use a user instance.");
        return builder.ConnectionString;
    }

    public static void TestConnection()
    {
        using var connection = OpenConnection();
        using var command = new SqlCommand("SELECT 1;", connection);
        command.ExecuteScalar();
    }

    public static DataTable Query(string sql, params SqlParameter[] parameters)
    {
        using var connection = OpenConnection();
        using var command = new SqlCommand(sql, connection);
        command.Parameters.AddRange(parameters);
        using var reader = command.ExecuteReader();
        var table = new DataTable();
        table.Load(reader);
        return table;
    }

    public static DataTable Call(string procedureName, params SqlParameter[] parameters)
    {
        using var connection = OpenConnection();
        using var command = new SqlCommand(procedureName, connection)
        {
            CommandType = CommandType.StoredProcedure
        };
        command.Parameters.AddRange(parameters);
        using var reader = command.ExecuteReader();
        var table = new DataTable();
        table.Load(reader);
        return table;
    }

    public static void Execute(string procedureName, params SqlParameter[] parameters)
    {
        using var connection = OpenConnection();
        using var command = new SqlCommand(procedureName, connection)
        {
            CommandType = CommandType.StoredProcedure
        };
        command.Parameters.AddRange(parameters);
        command.ExecuteNonQuery();
    }

    public static SqlParameter Parameter(string name, SqlDbType type, object? value, int size = 0)
    {
        var parameter = size > 0
            ? new SqlParameter(name, type, size)
            : new SqlParameter(name, type);
        parameter.Value = value ?? DBNull.Value;
        return parameter;
    }

    public static SqlParameter DecimalParameter(string name, decimal value, byte precision, byte scale)
    {
        return new SqlParameter(name, SqlDbType.Decimal)
        {
            Precision = precision,
            Scale = scale,
            Value = value
        };
    }
}
