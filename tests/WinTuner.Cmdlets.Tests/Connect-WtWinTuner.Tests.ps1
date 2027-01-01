Describe 'Connect-WtWinTuner' {
    AfterEach {
        $env:AZURE_CLOUD = $null
        Disconnect-WtWinTuner
    }

    It 'should connect to another cloud' {
        Connect-WtWinTuner -Token "fake-token" -Cloud China
        $token = Get-WtToken
        $token | Should -Be "fake-token"
    }

    It 'should read the cloud from AZURE_CLOUD' {
        $env:AZURE_CLOUD = "Mars"
        { Connect-WtWinTuner -Token "fake-token" -ErrorAction Stop } | Should -Throw "*Unknown cloud 'Mars'*"
    }

    It 'should require a client ID for interactive login to a national cloud' {
        $env:AZURE_CLIENT_ID = $null
        { Connect-WtWinTuner -Username "user@contoso.us" -Cloud USGov -ErrorAction Stop } | Should -Throw "*-ClientId*"
    }
}
