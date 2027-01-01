using Microsoft.Kiota.Abstractions;
using Microsoft.Kiota.Abstractions.Authentication;

namespace WingetIntune.Graph;

/// <summary>
/// Microsoft cloud deployments that offer Microsoft Graph.
/// </summary>
public enum GraphCloud
{
    /// <summary>Worldwide cloud, including GCC</summary>
    Global,

    /// <summary>US Government L4 (GCC High)</summary>
    USGov,

    /// <summary>US Government L5 (DoD)</summary>
    USGovDoD,

    /// <summary>China, operated by 21Vianet</summary>
    China,
}

/// <summary>
/// Endpoints of a <see cref="GraphCloud"/>.
/// </summary>
/// <remarks>See https://learn.microsoft.com/graph/deployments</remarks>
public sealed record GraphCloudEnvironment(GraphCloud Cloud, Uri GraphEndpoint, Uri AuthorityHost)
{
    public string GraphBetaUrl => new Uri(GraphEndpoint, "beta").ToString();

    public string DefaultScope => new Uri(GraphEndpoint, ".default").ToString();

    public static GraphCloudEnvironment For(GraphCloud cloud) => cloud switch
    {
        GraphCloud.Global => new(cloud, new Uri("https://graph.microsoft.com"), new Uri("https://login.microsoftonline.com")),
        GraphCloud.USGov => new(cloud, new Uri("https://graph.microsoft.us"), new Uri("https://login.microsoftonline.us")),
        GraphCloud.USGovDoD => new(cloud, new Uri("https://dod-graph.microsoft.us"), new Uri("https://login.microsoftonline.us")),
        GraphCloud.China => new(cloud, new Uri("https://microsoftgraph.chinacloudapi.cn"), new Uri("https://login.chinacloudapi.cn")),
        _ => throw new ArgumentOutOfRangeException(nameof(cloud), cloud, "Unknown cloud"),
    };

    /// <summary>
    /// Parse the name of a cloud, an empty value means <see cref="GraphCloud.Global"/>.
    /// </summary>
    /// <exception cref="ArgumentException">The value is not a known cloud</exception>
    public static GraphCloud ParseCloud(string? value)
    {
        if (string.IsNullOrWhiteSpace(value))
        {
            return GraphCloud.Global;
        }

        if (Enum.TryParse<GraphCloud>(value, ignoreCase: true, out var cloud) && Enum.IsDefined(typeof(GraphCloud), cloud))
        {
            return cloud;
        }

        throw new ArgumentException($"Unknown cloud '{value}', use one of: {string.Join(", ", Enum.GetNames(typeof(GraphCloud)))}", nameof(value));
    }
}

/// <summary>
/// Keeps track of the cloud an <see cref="IAuthenticationProvider"/> belongs to, so <see cref="GraphClientFactory"/> can use the matching endpoint.
/// </summary>
public sealed class CloudAuthenticationProvider : IAuthenticationProvider, IDisposable
{
    private readonly IAuthenticationProvider authenticationProvider;

    public CloudAuthenticationProvider(IAuthenticationProvider authenticationProvider, GraphCloudEnvironment environment)
    {
        this.authenticationProvider = authenticationProvider;
        Environment = environment;
    }

    public GraphCloudEnvironment Environment { get; }

    public Task AuthenticateRequestAsync(RequestInformation request, Dictionary<string, object>? additionalAuthenticationContext = null, CancellationToken cancellationToken = default)
        => authenticationProvider.AuthenticateRequestAsync(request, additionalAuthenticationContext, cancellationToken);

    public void Dispose() => (authenticationProvider as IDisposable)?.Dispose();
}
