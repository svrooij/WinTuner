using System.Net;
using System.Text;
using WingetIntune.Graph;
using WingetIntune.Internal.Msal;

namespace WingetIntune.Tests.Graph;

public class GraphCloudTests
{
    [Theory]
    [InlineData(GraphCloud.Global, "https://graph.microsoft.com/beta")]
    [InlineData(GraphCloud.USGov, "https://graph.microsoft.us/beta")]
    [InlineData(GraphCloud.USGovDoD, "https://dod-graph.microsoft.us/beta")]
    [InlineData(GraphCloud.China, "https://microsoftgraph.chinacloudapi.cn/beta")]
    public void CreateClient_UsesEndpointOfCloud(GraphCloud cloud, string expectedBaseUrl)
    {
        var provider = new CloudAuthenticationProvider(new StaticAuthenticationProvider("token"), GraphCloudEnvironment.For(cloud));
        var factory = new GraphClientFactory(new HttpClient { BaseAddress = new Uri("https://graph.microsoft.com/beta") });

        var client = factory.CreateClient(provider);

        Assert.Equal(expectedBaseUrl, client.RequestAdapter.BaseUrl);
    }

    [Fact]
    public async Task CustomRequests_UseEndpointOfCloud()
    {
        const string token = "token";
        var handler = Substitute.For<HttpMessageHandlerWrapper>();
        var response = new HttpResponseMessage(HttpStatusCode.Created)
        {
            Content = new StringContent(@"{""id"": ""1""}", Encoding.UTF8, "application/json")
        };
        handler.AddFakeResponse(
            "https://graph.microsoft.us/beta/deviceAppManagement/mobileApps/app-id/microsoft.graph.win32LobApp/contentVersions",
            HttpMethod.Post,
            "{}",
            response);
        var provider = new CloudAuthenticationProvider(new StaticAuthenticationProvider(token), GraphCloudEnvironment.For(GraphCloud.USGov));
        var client = new GraphClientFactory(new HttpClient(handler)).CreateClient(provider);

        var result = await client.Intune_CreateWin32LobAppContentVersionAsync("app-id");

        Assert.Equal("1", result?.Id);
    }

    [Theory]
    [InlineData(null, GraphCloud.Global)]
    [InlineData("", GraphCloud.Global)]
    [InlineData("usgov", GraphCloud.USGov)]
    [InlineData("China", GraphCloud.China)]
    public void ParseCloud_ReturnsCloud(string? value, GraphCloud expected)
    {
        Assert.Equal(expected, GraphCloudEnvironment.ParseCloud(value));
    }

    [Theory]
    [InlineData("Mars")]
    [InlineData("42")]
    public void ParseCloud_ThrowsForUnknownCloud(string value)
    {
        Assert.Throws<ArgumentException>(() => GraphCloudEnvironment.ParseCloud(value));
    }
}
