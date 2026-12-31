## HTTP checks against the local test server: results, redirects, errors,
## timeout, cancel and exit while checking.

param([string]$BinDir)

Test-Case "check updates size and date" {
  $e = New-TestEnv "http-basic" $BinDir
  Set-Items $e @(ItemLine "page" (Url "/target"))
  $m = Get-ServerMark
  [void](Start-Wwwc $e); Send-Command $e $CMD_ALLCHECK
  Assert-True (Wait-Until { (Get-ServerLog $m) -match "^GET /target " } 15) "server received GET /target"
  Wait-CheckEnd $e
  Assert-Equal 0 (Stop-Wwwc $e) "exit code"
  $i = Get-SavedItem $e "page"
  Assert-Equal "67" $i.Size "size"
  Assert-True ($i.Date -ne "") "date is set"
  Assert-Equal "" $i.ErrStatus "no error"
}

Test-Case "redirects (302 relative, 301 absolute)" {
  $e = New-TestEnv "http-redirect" $BinDir
  Set-Items $e @((ItemLine "r302" (Url "/r302")), (ItemLine "r301" (Url "/r301" "127.0.0.2")))
  $m = Get-ServerMark
  [void](Start-Wwwc $e); Send-Command $e $CMD_ALLCHECK
  Assert-True (Wait-Until { @((Get-ServerLog $m) -match "^GET /target ").Count -ge 2 } 20) "both redirects followed to /target"
  Wait-CheckEnd $e
  Assert-Equal 0 (Stop-Wwwc $e) "exit code"
  foreach ($t in "r302", "r301") {
    $i = Get-SavedItem $e $t
    Assert-Equal "67" $i.Size "$t size"
    Assert-Equal "" $i.ErrStatus "$t no error"
  }
}

Test-Case "redirects (303, 308, scheme-relative)" {
  $e = New-TestEnv "http-redirect2" $BinDir
  Set-Items $e @((ItemLine "r303" (Url "/r303")), (ItemLine "r308" (Url "/r308" "127.0.0.2")), (ItemLine "rproto" (Url "/rproto" "127.0.0.3")))
  $m = Get-ServerMark
  [void](Start-Wwwc $e); Send-Command $e $CMD_ALLCHECK
  Assert-True (Wait-Until { @((Get-ServerLog $m) -match "^GET /target ").Count -ge 3 } 20) "all redirects followed to /target ($(Get-ServerLog $m))"
  Wait-CheckEnd $e
  Assert-Equal 0 (Stop-Wwwc $e) "exit code"
  foreach ($t in "r303", "r308", "rproto") {
    $i = Get-SavedItem $e $t
    Assert-Equal "67" $i.Size "$t size"
    Assert-Equal "" $i.ErrStatus "$t no error"
  }
}

Test-Case "a URL with a query or fragment and no path" {
  $e = New-TestEnv "http-nopath" $BinDir
  $port = $script:ServerPort
  # ':' and '@' in the query were taken for the port and the user name
  Set-Items $e @((ItemLine "colon" "http://127.0.0.1:${port}?x=a:b"), (ItemLine "at" "http://127.0.0.2:${port}?u=a@b"),
    (ItemLine "hash" "http://127.0.0.3:${port}#a:b"), (ItemLine "user" "http://u:p@127.0.0.4:${port}/target?u=a@b"))
  $m = Get-ServerMark
  [void](Start-Wwwc $e); Send-Command $e $CMD_ALLCHECK
  Assert-True (Wait-Until { @((Get-ServerLog $m) -match "^GET ").Count -ge 4 } 15) "all pages are requested"
  Wait-CheckEnd $e
  Assert-Equal 0 (Stop-Wwwc $e) "exit code"
  $log = Get-ServerLog $m
  foreach ($r in "/?x=a:b", "/?u=a@b", "/", "/target?u=a@b") {
    Assert-True (@($log | Where-Object { $_.StartsWith("GET $r ") }).Count -ge 1) "GET $r ($($log -join ' | '))"
  }
  foreach ($t in "colon", "at", "hash", "user") {
    $i = Get-SavedItem $e $t
    Assert-Equal "67" $i.Size "$t size"
    Assert-Equal "" $i.ErrStatus "$t no error"
  }
}

Test-Case "redirect to a non-HTTP URL is refused" {
  $e = New-TestEnv "http-301bad" $BinDir
  Set-Items $e @(ItemLine "bad" (Url "/r301bad"))
  $m = Get-ServerMark
  [void](Start-Wwwc $e); Send-Command $e $CMD_ALLCHECK
  Assert-True (Wait-Until { (Get-ServerLog $m) -match "^GET /r301bad " } 15) "page was checked"
  Wait-CheckEnd $e
  Assert-Equal 0 (Stop-Wwwc $e) "exit code"
  $i = Get-SavedItem $e "bad"
  Assert-Equal (Url "/r301bad") $i.Url "check URL is not changed"
  Assert-True (($i.Status -band 2) -ne 0) "status has ST_ERROR (status $($i.Status))"
  Assert-True ($i.ErrStatus -ne "") "error text is set"
}

Test-Case "connection error is stored on the item" {
  $e = New-TestEnv "http-error" $BinDir
  Set-Items $e @(ItemLine "refused" "http://127.0.0.1:1/x")
  [void](Start-Wwwc $e); Send-Command $e $CMD_ALLCHECK
  Wait-CheckEnd $e
  Assert-Equal 0 (Stop-Wwwc $e) "exit code"
  $i = Get-SavedItem $e "refused"
  Assert-True (($i.Status -band 2) -ne 0) "status has ST_ERROR (status $($i.Status))"
  Assert-True ($i.ErrStatus -match "WinHttpSendRequest") "error text names the failed call ('$($i.ErrStatus)')"
}

Test-Case "a protocol whose DLL cannot be loaded does not take over other URLs" {
  $e = New-TestEnv "http-missingdll" $BinDir
  # the first protocol's DLL does not exist: its scheme stays empty, which matched every URL
  [IO.File]::WriteAllText((Join-Path $e.Data "user.ini"),
    "[PROTOCOL]`r`nProtocolCnt=2`r`ntitle-0=MISSING`r`nDLL-0=wwwc-missing-protocol.dll`r`nFuncHeader-0=MISSING_`r`nUpIconIndex-0=-1`r`ntitle-1=HTTP`r`nDLL-1=wwwc.dll`r`nFuncHeader-1=HTTP_`r`nUpIconIndex-1=-1`r`n[UPMSG]`r`nUPSnd=0`r`nUPMsg=0`r`n", $script:Enc)
  Set-Items $e @(ItemLine "page" (Url "/missingdll"))
  $m = Get-ServerMark
  [void](Start-Wwwc $e); Send-Command $e $CMD_ALLCHECK
  Assert-True (Wait-Until { (Get-ServerLog $m) -match "^GET /missingdll " } 15) "the HTTP item is checked ($(Get-ServerLog $m))"
  Wait-CheckEnd $e
  Assert-Equal 0 (Stop-Wwwc $e) "exit code"
  $i = Get-SavedItem $e "page"
  Assert-Equal "67" $i.Size "size"
  Assert-Equal "" $i.ErrStatus "no error"
}

Test-Case "changing the protocols while checking stops the check first" {
  $e = New-TestEnv "http-protochange" $BinDir
  [IO.File]::WriteAllText((Join-Path $e.Data "user.ini"),
    "[PROTOCOL]`r`nProtocolCnt=2`r`ntitle-0=HTTP`r`nDLL-0=wwwc.dll`r`nFuncHeader-0=HTTP_`r`nUpIconIndex-0=-1`r`ntitle-1=FILE`r`nDLL-1=wwwc.dll`r`nFuncHeader-1=FILE_`r`nUpIconIndex-1=-1`r`n[UPMSG]`r`nUPSnd=0`r`nUPMsg=0`r`n", $script:Enc)
  Set-Items $e @(ItemLine "slow" (Url "/slow-protochange"))
  $m = Get-ServerMark
  [void](Start-Wwwc $e); Send-Command $e $CMD_ALLCHECK
  Assert-True (Wait-Until { (Get-ServerLog $m) -match "^GET /slow-protochange " } 15) "check started"
  # Options > Protocols: delete FILE (not in use) and press OK while the HTTP item is being checked
  Send-Command $e 40090                                         # ID_MENUITEM_OPTION
  [void](Wait-Until { $script:opt = Get-Dialogs $e | Select-Object -First 1; $null -ne $script:opt } 10)
  $opt = $script:opt
  Assert-True ($null -ne $opt) "options opened"
  if ($opt) {
    [void][WwwcWin]::SendMessage($opt.Handle, 0x0400 + 101, [IntPtr]2, [IntPtr]::Zero)          # PSM_SETCURSEL: protocol page
    Start-Sleep -Milliseconds 500
    $page = [WwwcWin]::SendMessage($opt.Handle, 0x0400 + 118, [IntPtr]::Zero, [IntPtr]::Zero)
    [WwwcList]::Select([WwwcWin]::GetDlgItem($page, 1007), 1)                                    # IDC_LIST_PROTOCOL: FILE
    [void][WwwcWin]::PostMessage($page, 0x0111, [IntPtr]1009, [IntPtr]::Zero)                   # IDC_BUTTON_DELETE
    # confirmation: Yes
    [void](Wait-Until { $script:q = Get-Dialogs $e | Where-Object { $_.Handle -ne $opt.Handle -and [WwwcWin]::GetDlgItem($_.Handle, 6) -ne [IntPtr]::Zero } | Select-Object -First 1; $null -ne $script:q } 5)
    if ($script:q) { [void][WwwcWin]::PostMessage($script:q.Handle, 0x0111, [IntPtr]6, [IntPtr]::Zero) }
    Start-Sleep -Milliseconds 500
    [void][WwwcWin]::PostMessage([WwwcWin]::GetDlgItem($opt.Handle, 1), 0x00F5, [IntPtr]::Zero, [IntPtr]::Zero)   # OK
    Assert-True (Wait-Until { -not [WwwcWin]::IsWindow($opt.Handle) } 10) "options closed"
  }
  # the slow response arrives after 30 seconds: a check that was not stopped would store its size
  Start-Sleep 33
  Assert-True (-not $e.Process.HasExited) "WWWC is running"
  Assert-Equal 0 (Stop-Wwwc $e) "exit code"
  $i = Get-SavedItem $e "slow"
  Assert-Equal "" $i.Size "the check was stopped before the response arrived"
  Assert-True (($script:Enc.GetString([IO.File]::ReadAllBytes((Join-Path $e.Data "user.ini")))) -match 'ProtocolCnt="?1"?') "the protocol change was applied"
}

Test-Case "timeout" {
  $e = New-TestEnv "http-timeout" $BinDir
  [IO.File]::WriteAllText((Join-Path $e.Bin "wwwc.ini"), "[CHECK]`r`nTimeOut=3`r`n", $script:Enc)
  Set-Items $e @(ItemLine "slow" (Url "/slow-timeout"))
  [void](Start-Wwwc $e); Send-Command $e $CMD_ALLCHECK
  Start-Sleep 8
  Assert-True (-not $e.Process.HasExited) "WWWC is running"
  Assert-Equal 0 (Stop-Wwwc $e) "exit code"
  Assert-Equal 4 (Get-SavedItem $e "slow").Status "status is ST_TIMEOUT"
}

Test-Case "cancel while requests are blocked does not leak handles" {
  $e = New-TestEnv "http-cancel" $BinDir
  Set-Items $e @(1..4 | ForEach-Object { ItemLine "slow$_" (Url "/slow$_" "127.0.0.$($_ + 1)") })
  [void](Start-Wwwc $e)
  $rounds = { for ($i = 0; $i -lt 20; $i++) { Send-Command $e $CMD_ALLCHECK; Start-Sleep -Milliseconds (200 + 30 * $i); Send-Command $e $CMD_CHECKEND; Start-Sleep -Milliseconds 300 } }
  & $rounds; Start-Sleep 2; $h1 = Get-HandleCount $e
  & $rounds; Start-Sleep 2; $h2 = Get-HandleCount $e
  Assert-True (-not $e.Process.HasExited) "WWWC is running"
  # one leaked handle per request (80 requests) was the old behavior
  Assert-True (($h2 - $h1) -lt 60) "handle count after 20 more rounds: $h1 -> $h2"
  Assert-Equal 0 (Stop-Wwwc $e) "exit code"
}

Test-Case "exit while receiving" {
  $e = New-TestEnv "http-exit" $BinDir
  Set-Items $e @((ItemLine "drip1" (Url "/drip1")), (ItemLine "drip2" (Url "/drip2" "127.0.0.2")))
  [void](Start-Wwwc $e)
  for ($i = 0; $i -lt 3; $i++) { Send-Command $e $CMD_ALLCHECK; Start-Sleep 2; Send-Command $e $CMD_CHECKEND; Start-Sleep -Milliseconds 500 }
  Send-Command $e $CMD_ALLCHECK; Start-Sleep 2
  Assert-Equal 0 (Stop-Wwwc $e) "exit code"
}

Test-Case "proxy set in the item properties is used" {
  $e = New-TestEnv "http-itemproxy" $BinDir
  # Option2: NOPROXY=0;;SETPROXY=1;;PROXY;;PORT;;... (the host does not exist: only the proxy can answer)
  Set-Items $e @(ItemLine "viaproxy" "http://wwwc-item-proxy.invalid/x" "0;;1;;127.0.0.1;;$($script:ServerPort);;0;;;;;;;;0")
  $m = Get-ServerMark
  [void](Start-Wwwc $e); Send-Command $e $CMD_ALLCHECK
  Assert-True (Wait-Until { (Get-ServerLog $m) -match "^GET http://wwwc-item-proxy.invalid/x " } 15) "request went through the item's proxy ($(Get-ServerLog $m))"
  Wait-CheckEnd $e
  Assert-Equal 0 (Stop-Wwwc $e) "exit code"
  Assert-Equal "" (Get-SavedItem $e "viaproxy").ErrStatus "no error"
}

Test-Case "Windows proxy settings" {
  $e = New-TestEnv "http-sysproxy" $BinDir
  # Proxy=2: Windows settings. With no proxy configured for loopback the request goes
  # directly, and the proxy password must not be sent to the site
  [IO.File]::WriteAllText((Join-Path $e.Bin "wwwc.ini"),
    "[PROXY]`r`nProxy=2`r`npServer=192.0.2.1`r`npPort=8080`r`npNoCache=0`r`npUsePass=1`r`npUser=pu`r`npPass=$(-join ([Text.Encoding]::ASCII.GetBytes('pp') | ForEach-Object { '{0:x2}' -f ($_ -bxor 0xFF) }))`r`n", $script:Enc)
  Set-Items $e @(ItemLine "page" (Url "/sysproxy"))
  $m = Get-ServerMark
  [void](Start-Wwwc $e); Send-Command $e $CMD_ALLCHECK
  Assert-True (Wait-Until { (Get-ServerLog $m) -match "^GET /sysproxy " } 15) "page was checked ($(Get-ServerLog $m))"
  Assert-True ((Get-ServerLog $m) -cmatch "^GET /sysproxy auth=None proxy_auth=None") "no proxy credentials were sent to the site"
  Start-Sleep 1
  Assert-Equal 0 (Stop-Wwwc $e) "exit code"
}

$IDC_BUTTON_EDIT = 1011   # WWWC/resource.h: protocol page "Properties"

Test-Case "HTTP settings: choose the Windows proxy settings" {
  $e = New-TestEnv "http-proxyui" $BinDir
  Set-Items $e @(ItemLine "page" (Url "/target"))
  [void](Start-Wwwc $e)
  Send-Command $e 40090                                         # ID_MENUITEM_OPTION
  [void](Wait-Until { $script:opt = Get-Dialogs $e | Select-Object -First 1; $null -ne $script:opt } 10)
  $opt = $script:opt
  [void][WwwcWin]::SendMessage($opt.Handle, 0x0400 + 101, [IntPtr]2, [IntPtr]::Zero)          # PSM_SETCURSEL: protocol page
  Start-Sleep -Milliseconds 500
  $page = [WwwcWin]::SendMessage($opt.Handle, 0x0400 + 118, [IntPtr]::Zero, [IntPtr]::Zero)
  [WwwcList]::Select([WwwcWin]::GetDlgItem($page, 1007), 0)                                    # IDC_LIST_PROTOCOL: HTTP
  [void][WwwcWin]::PostMessage($page, 0x0111, [IntPtr]$IDC_BUTTON_EDIT, [IntPtr]::Zero)
  [void](Wait-Until { $script:http = Get-Dialogs $e | Where-Object { $_.Handle -ne $opt.Handle } | Select-Object -First 1; $null -ne $script:http } 10)
  $http = $script:http
  Assert-True ($null -ne $http) "HTTP settings opened"
  if ($http) {
    $hp = [WwwcWin]::SendMessage($http.Handle, 0x0400 + 118, [IntPtr]::Zero, [IntPtr]::Zero)
    [void][WwwcWin]::SendMessage([WwwcWin]::GetDlgItem($hp, 1050), 0x00F5, [IntPtr]::Zero, [IntPtr]::Zero)   # BM_CLICK: Windows settings
    Assert-True (-not [WwwcWin]::IsWindowEnabled([WwwcWin]::GetDlgItem($hp, 1002))) "the proxy server field is disabled"
    [void][WwwcWin]::PostMessage([WwwcWin]::GetDlgItem($http.Handle, 1), 0x00F5, [IntPtr]::Zero, [IntPtr]::Zero)
    [void](Wait-Until { -not [WwwcWin]::IsWindow($http.Handle) } 5)
  }
  [void][WwwcWin]::PostMessage([WwwcWin]::GetDlgItem($opt.Handle, 1), 0x00F5, [IntPtr]::Zero, [IntPtr]::Zero)
  [void](Wait-Until { -not [WwwcWin]::IsWindow($opt.Handle) } 5)
  Assert-Equal 0 (Stop-Wwwc $e) "exit code"
  Assert-True ((Get-Content (Join-Path $e.Bin "wwwc.ini")) -contains "Proxy=2") "wwwc.ini has Proxy=2"
}


Test-Case "the META check reads values in single quotes and without quotes" {
  $e = New-TestEnv "http-meta" $BinDir
  $expected = [ordered]@{ double = "v 0"; single = "v 1"; bare = "v2"; mixed = "it's v3"; order = "v 4"; closed = "v5" }
  $n = 0
  Set-Items $e @($expected.Keys | ForEach-Object {
    $f = (ItemLine $_ (Url "/meta-$_" "127.0.0.$($n++ % 5 + 1)")).Split("`t")
    $f[9] = (@("2", "0", "0", "0", "1", "name", "wwwc", "content", "0") -join ";;"); $f -join "`t" })
  $m = Get-ServerMark
  [void](Start-Wwwc $e); Send-Command $e $CMD_ALLCHECK
  Assert-True (Wait-Until { @((Get-ServerLog $m) -match "^GET /meta-").Count -ge $expected.Count } 15) "all pages are requested"
  Wait-CheckEnd $e
  Assert-Equal 0 (Stop-Wwwc $e) "exit code"
  foreach ($t in $expected.Keys) { Assert-Equal $expected[$t] (Get-SavedItem $e $t).Date "$t" }
}

Test-Case "HTTP/1.1 chunked body is not decoded twice" {
  $e = New-TestEnv "http-chunked" $BinDir
  # Force GET, size comparison only, and an MD5 check to read the complete body.
  $fields = (ItemLine "chunked" (Url "/chunked")).Split("`t")
  $fields[2] = "8"
  $fields[9] = (@("2", "1", "0", "0", "0", "", "", "", "1") -join ";;")
  $fields[15] = "41390559c58a863397c1d503bc92a264"
  Set-Items $e @($fields -join "`t")
  [void](Start-Wwwc $e); Send-Command $e $CMD_ALLCHECK
  [void](Wait-Until { (Get-ServerLog) -match "^GET /chunked " } 10)
  Wait-CheckEnd $e
  Assert-Equal 0 (Stop-Wwwc $e) "exit code"
  $item = Get-SavedItem $e "chunked"
  Assert-Equal "8" $item.Size "decoded body length excludes the header and NUL"
  Assert-Equal "" $item.ErrStatus "chunked request succeeded"
  $fields = ($script:Enc.GetString([IO.File]::ReadAllBytes($e.ItemFile))).TrimEnd("`r", "`n").Split("`t")
  Assert-Equal "41390559c58a863397c1d503bc92a264" $fields[15] "digest includes the first body line"
}

# MD5 of an item checked with GET and the MD5 option (saved in DLLData2)
function Get-CheckedMd5([string]$Name, [string]$Path, [string]$NoTagSize = "0", [string]$Filter = "") {
  $e = New-TestEnv $Name $BinDir
  if ($Filter) { [IO.File]::WriteAllText((Join-Path $e.Bin "filter.txt"), $Filter, $script:Enc) }
  $fields = (ItemLine "page" (Url $Path)).Split("`t")
  $fields[9] = (@("2", "0", "0", $NoTagSize, "0", "", "", "", "1") -join ";;")
  Set-Items $e @($fields -join "`t")
  [void](Start-Wwwc $e); Send-Command $e $CMD_ALLCHECK
  Wait-CheckEnd $e
  Assert-Equal 0 (Stop-Wwwc $e) "exit code"
  ($script:Enc.GetString([IO.File]::ReadAllBytes($e.ItemFile))).TrimEnd("`r", "`n").Split("`t")[15]
}
function Get-Md5([byte[]]$Bytes) { [Convert]::ToHexString([Security.Cryptography.MD5]::HashData($Bytes)).ToLower() }

Test-Case "a change to a character that CompareString ignores is an update" {
  $e = New-TestEnv "http-emojimeta" $BinDir
  # CompareString (without flags) returns "equal" for U+1F600 and U+1F601
  $lines = foreach ($x in @(@("changed", "`u{1F600}"), @("same", "`u{1F601}"))) {
    $f = (ItemLine $x[0] (Url "/emoji-meta?$($x[0])")).Split("`t")
    $f[3] = "v$($x[1])"
    $f[9] = (@("2", "0", "0", "0", "1", "name", "wwwc", "content", "0") -join ";;"); $f -join "`t"
  }
  Set-Items $e $lines
  $m = Get-ServerMark
  [void](Start-Wwwc $e); Send-Command $e $CMD_ALLCHECK
  Assert-True (Wait-Until { @((Get-ServerLog $m) -match "^GET /emoji-meta").Count -ge 2 } 15) "both pages are requested"
  Wait-CheckEnd $e
  Assert-Equal 0 (Stop-Wwwc $e) "exit code"
  Assert-Equal "v`u{1F601}*" (Get-SavedItem $e "changed").Date "the changed value is marked"
  Assert-Equal "v`u{1F601}" (Get-SavedItem $e "same").Date "the same value is not marked"
}

Test-Case "the MD5 check covers the whole body when the size is counted without tags" {
  $body = [Text.Encoding]::ASCII.GetBytes("<html><head><title>target page</title></head><body>ok</body></html>")
  Assert-Equal (Get-Md5 $body) (Get-CheckedMd5 "http-md5-notag" "/target" "1") "digest"
}

Test-Case "the MD5 check covers the data after a NUL" {
  $body = [Text.Encoding]::ASCII.GetBytes("before`0after")
  Assert-Equal (Get-Md5 $body) (Get-CheckedMd5 "http-md5-nul" "/nul") "digest"
}

Test-Case "the MD5 check stays within the converted page when the filter does not match" {
  # the received Shift_JIS page is replaced by its UTF-8 form also when the filter fails
  $page = "<html><body><div>" + ("`u{3042}" * 3000) + "</div><p>`u{7D42}`u{308F}`u{308A}</p></body></html>"
  $md5 = Get-CheckedMd5 "http-md5-filter" "/filter-sjis" "0" "S`t$(Url '/filter-sjis')`t<nomatch>`t</nomatch>`r`n"
  Assert-Equal (Get-Md5 ([Text.Encoding]::UTF8.GetBytes($page))) $md5 "digest"
}
