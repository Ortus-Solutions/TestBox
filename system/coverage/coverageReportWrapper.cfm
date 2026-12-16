<!---
	HTML template for the standalone Code Coverage reporter: the coverage card first, then the
	passthrough reporter's own results. Uses the same assets as the TestBox HTML reporters, inline.
 --->
<cfset local.browser = new testbox.system.coverage.browser.CodeBrowser( opts.coverageTresholds )>
<cfoutput>
<!DOCTYPE html>
<html lang="en" data-bs-theme="light">
<head>
	<meta charset="utf-8">
	<meta name="viewport" content="width=device-width, initial-scale=1">
	<meta name="color-scheme" content="light dark">
	<meta name="generator" content="TestBox v#testbox.getVersion()#">
	<title>Pass: #results.getTotalPass()# Fail: #results.getTotalFail()# Errors: #results.getTotalError()# | Coverage | TestBox</title>
	<script>#local.browser.asset( "js/theme-init.js" )#</script>
	<style>#local.browser.asset( "vendor/bootstrap.min.css" )#</style>
	<style>#local.browser.asset( "css/testbox.css" )#</style>
</head>
<body>
	#local.browser.asset( "vendor/icons.svg" )#
	<main class="container-xl tb-report py-3">
		#statsHTML#

		<section class="card mb-3">
			<header class="card-header d-flex align-items-center gap-2">
				<svg class="tb-icon" aria-hidden="true"><use href="##i-check-circle-fill"/></svg>
				<h2 class="h6 m-0">Test results</h2>
				<span class="ms-auto small text-body-secondary tb-num">#results.getTotalPass()# passed &middot; #results.getTotalFail()# failed &middot; #results.getTotalError()# errors</span>
			</header>
			<div class="card-body">#nestedReporterResult#</div>
		</section>
	</main>
</body>
</html>
</cfoutput>
