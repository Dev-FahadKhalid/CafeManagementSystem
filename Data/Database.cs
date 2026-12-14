using System.Data;
using Microsoft.Data.SqlClient;

namespace CafeManagementSystem.Data;

internal static class Database
{
    private static readonly string DefaultConnectionString = new SqlConnectionStringBuilder
    {
        DataSource = "localhost",
        InitialCatalog = "CafeManagementSystem",
        IntegratedSecurity = true,
        Encrypt = true,
        TrustServerCertificate = true,
        ConnectTimeout = 5,
        ApplicationName = "CafeManagementSystem"
    }.ConnectionString;

    public static SqlConnection OpenConnection()
    {
        var configuredConnectionString = Environment.GetEnvironmentVariable("CAFE_DB_CONNECTION");
        var connection = new SqlConnection(string.IsNullOrWhiteSpace(configuredConnectionString)
            ? DefaultConnectionString
            : configuredConnectionString);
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
