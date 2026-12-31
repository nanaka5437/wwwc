## Upstream archiving remains functional with this fork's extended Option2 layout.
param([string]$BinDir)

Test-Case 'upstream archive stores the checked page beside the user data folder' {
  $e = New-TestEnv 'archive-page' $BinDir
  Set-Items $e @(ItemLine 'archived page' (Url '/target'))
  [void](Start-Wwwc $e)
  Send-Command $e $CMD_ALLCHECK
  $archive = $e.Data + '.archive'
  $saved = Wait-Until {
    @(Get-ChildItem -LiteralPath $archive -Filter '*.html' -File -Recurse -ErrorAction SilentlyContinue).Count -ge 1
  } 15
  Assert-True $saved 'archive page was written (a one-generation archive has no index)'
  if ($saved) {
    $pages = @(Get-ChildItem -LiteralPath $archive -Filter '*.html' -File -Recurse | Where-Object Name -ne 'index.html')
    Assert-True (@($pages | Where-Object { (Get-Content -LiteralPath $_.FullName -Raw) -match 'target page' }).Count -gt 0) 'archived HTML contains the checked page'
  }
  Assert-Equal 0 (Stop-Wwwc $e) 'exit code'
  Assert-Equal '' (Get-SavedItem $e 'archived page').ErrStatus 'check succeeded'
}

Test-Case 'per-item archive disable keeps its field separate from the certificate exception' {
  $e = New-TestEnv 'archive-disabled' $BinDir
  $options = [string[]](@('0') * 15)
  $options[8] = '1'  # legacy fork: ignore certificate errors
  $options[9] = '1'  # upstream extension: do not archive
  Set-Items $e @(ItemLine 'not archived' (Url '/target') ($options -join ';;'))
  [void](Start-Wwwc $e)
  $mark = Get-ServerMark
  Send-Command $e $CMD_ALLCHECK
  Assert-True (Wait-Until { (Get-ServerLog $mark) -match '^GET /target ' } 10) 'page was checked'
  Wait-CheckEnd $e
  Assert-Equal 0 (Stop-Wwwc $e) 'exit code'
  Assert-True (-not (Test-Path ($e.Data + '.archive'))) 'disabled item did not create an archive'
  $saved = Get-SavedItem $e 'not archived'
  Assert-Equal '' $saved.ErrStatus 'check succeeded'
  $savedOptions = $saved.Option2 -split ';;'
  Assert-Equal '1' $savedOptions[8] 'legacy certificate exception preserved'
  Assert-Equal '1' $savedOptions[9] 'archive disable preserved'
}

Test-Case 'a URL after a string in an EUC-JP or Latin-1 style sheet is archived' {
  $e = New-TestEnv 'archive-css' $BinDir
  [IO.File]::WriteAllText((Join-Path $e.Bin 'wwwc.ini'), "[ARCHIVE]`r`nBrowser=0`r`n", $script:Enc)
  Set-Items $e @(ItemLine 'css page' (Url '/archive-css'))
  [void](Start-Wwwc $e)
  Send-Command $e $CMD_ALLCHECK
  $archive = $e.Data + '.archive'
  # the last byte of the string was taken for a Shift_JIS lead byte and the closing quote skipped
  $css = { @(Get-ChildItem -LiteralPath $archive -Filter '*.css' -File -Recurse -ErrorAction SilentlyContinue |
      ForEach-Object { [Text.Encoding]::GetEncoding('iso-8859-1').GetString([IO.File]::ReadAllBytes($_.FullName)) }) }
  Assert-True (Wait-Until { @(& $css).Count -ge 3 } 15) 'the style sheets are archived'
  Start-Sleep 1
  Assert-Equal 0 (Stop-Wwwc $e) 'exit code'
  foreach ($name in 'euc', 'latin1', 'sjis') {
    $text = @(& $css | Where-Object { $_ -match "/\* $name \*/" })[0]
    Assert-True ($null -ne $text -and $text -match 'background:url\(' -and $text -notmatch 'url\(/pic') "$name style sheet refers to the archived image ($text)"
  }
}

Test-Case 'archived resources are marked as downloaded and data: pages are dropped' {
  $e = New-TestEnv 'archive-res' $BinDir
  Set-Items $e @(ItemLine 'resource page' (Url '/archive-res'))
  [void](Start-Wwwc $e)
  Send-Command $e $CMD_ALLCHECK
  $archive = $e.Data + '.archive'
  $saved = Wait-Until {
    @(Get-ChildItem -LiteralPath $archive -Filter '*.svg' -File -Recurse -ErrorAction SilentlyContinue).Count -ge 1 -and
    @(Get-ChildItem -LiteralPath $archive -Filter '*.html' -File -Recurse -ErrorAction SilentlyContinue | Where-Object Name -ne 'index.html').Count -ge 1
  } 15
  Assert-True $saved 'the page and its SVG were archived'
  Start-Sleep 1
  Assert-Equal 0 (Stop-Wwwc $e) 'exit code'
  if ($saved) {
    foreach ($svg in @(Get-ChildItem -LiteralPath $archive -Filter '*.svg' -File -Recurse)) {
      $zone = Get-Content -LiteralPath $svg.FullName -Stream Zone.Identifier -Raw -ErrorAction SilentlyContinue
      Assert-True ("$zone" -match 'ZoneId=3') "$($svg.Name) has the Mark of the Web"
    }
    $page = @(Get-ChildItem -LiteralPath $archive -Filter '*.html' -File -Recurse | Where-Object Name -ne 'index.html' |
      Where-Object { (Get-Content -LiteralPath $_.FullName -Raw) -match 'resource page' })[0]
    Assert-True ($null -ne $page) 'archived HTML contains the page'
    if ($null -ne $page) {
      $html = Get-Content -LiteralPath $page.FullName -Raw
      Assert-True ($html -match 'data:image/png') 'data: image is kept'
      Assert-True ($html -notmatch 'data:text/html') 'data: page link is dropped'
    }
  }
}

Test-Case 'the page after a self-closing script or style in an inline SVG is archived' {
  $e = New-TestEnv 'archive-svg' $BinDir
  [IO.File]::WriteAllText((Join-Path $e.Bin 'wwwc.ini'), "[ARCHIVE]`r`nBrowser=0`r`n", $script:Enc)
  Set-Items $e @(ItemLine 'svg page' (Url '/archive-svg'))
  [void](Start-Wwwc $e)
  Send-Command $e $CMD_ALLCHECK
  $archive = $e.Data + '.archive'
  $script:svgHtml = $null
  $saved = Wait-Until {
    $f = @(Get-ChildItem -LiteralPath $archive -Filter '*.html' -File -Recurse -ErrorAction SilentlyContinue |
      Where-Object Name -ne 'index.html')[0]
    if ($null -ne $f) { $script:svgHtml = Get-Content -LiteralPath $f.FullName -Raw }
    -not [string]::IsNullOrEmpty($script:svgHtml)
  } 15
  Assert-True $saved 'the page was archived'
  Start-Sleep 1
  Assert-Equal 0 (Stop-Wwwc $e) 'exit code'
  Assert-True ($script:svgHtml -match 'after the svg') 'the text after the SVG is kept'
  Assert-True ($script:svgHtml -match 'end of page') 'the end of the page is kept'
  Assert-True ($script:svgHtml -notmatch 'removed_script') 'the script after the SVG is removed'
}

foreach ($js in '0', '1') {
  Test-Case "a relative xlink:href is made absolute in the archive (JavaScript option $js)" {
    $e = New-TestEnv "archive-xlink$js" $BinDir
    [IO.File]::WriteAllText((Join-Path $e.Bin 'wwwc.ini'), "[ARCHIVE]`r`nBrowser=0`r`n", $script:Enc)
    $options = @('0', '', '', '', '0', '', '', '', '0', '0', '0', '0', $js, '1', '')
    Set-Items $e @(ItemLine 'xlink page' (Url '/archive-xlink') ($options -join ';;'))
    [void](Start-Wwwc $e)
    Send-Command $e $CMD_ALLCHECK
    $archive = $e.Data + '.archive'
    $page = { @(Get-ChildItem -LiteralPath $archive -Filter '*.html' -File -Recurse -ErrorAction SilentlyContinue |
        Where-Object Name -ne 'index.html' | ForEach-Object { Get-Content -LiteralPath $_.FullName -Raw } | Where-Object { $_ -match 'xlink page' })[0] }
    Assert-True (Wait-Until { $null -ne (& $page) } 15) 'the page was archived'
    Start-Sleep 1
    Assert-Equal 0 (Stop-Wwwc $e) 'exit code'
    $html = "$(& $page)"
    Assert-True ($html.Contains("xlink:href=`"$(Url '/linked')`"")) "the link is absolute ($html)"
    Assert-True ($html.Contains('xlink:href="#shape"')) 'a reference in the page is kept'
  }
}
