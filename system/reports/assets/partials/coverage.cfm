<!--- Code coverage summary card. Shown when coverage was collected. The coverage browser has the full detail. --->
<cfset local.data     = variables.results.getCoverageData()>
<cfset local.stats    = local.data.stats>
<cfset local.options  = variables.testbox.getCoverageService().getCoverageOptions()>
<cfset local.browser  = new testbox.system.coverage.browser.CodeBrowser( local.options.coverageTresholds )>
<cfset local.percent  = numberFormat( local.stats.percTotalCoverage * 100, "9.9" )>
<cfset local.tone     = local.browser.percentToTone( local.percent )>
<cfset local.counts   = local.browser.toneCounts( local.data.qryData )>
<cfset local.hasBranches = structKeyExists( local.stats, "hasBranchCoverage" ) AND local.stats.hasBranchCoverage>
<cfset local.good     = local.options.coverageTresholds.good>
<cfset local.bad      = local.options.coverageTresholds.bad>
<cfset local.browserURL = "">
<cfif len( local.data.browserResults )>
	<cfset local.browserURL = "file://" & ( left( local.data.browserResults, 1 ) == "/" ? "" : "/" ) & local.data.browserResults & "index.html">
</cfif>
<cfset local.reports = []>
<cfif len( local.data.coberturaResults )><cfset arrayAppend( local.reports, { icon : "braces", label : "Cobertura", path : local.data.coberturaResults } )></cfif>
<cfif len( local.data.lcovResults )><cfset arrayAppend( local.reports, { icon : "braces", label : "LCOV", path : local.data.lcovResults } )></cfif>
<cfif len( local.data.sonarQubeResults )><cfset arrayAppend( local.reports, { icon : "braces", label : "SonarQube", path : local.data.sonarQubeResults } )></cfif>
<cfif len( local.data.browserResults )><cfset arrayAppend( local.reports, { icon : "eye", label : "Browser", path : local.data.browserResults } )></cfif>
<cfoutput>
<section class="cv-card cv-#local.tone# tb-coverage mb-3" aria-labelledby="tb-coverage-title" x-data="{ coverageOpen: false }">
	<div class="cvc">
		<div class="cv-ring" style="--p:#local.percent#" role="img" aria-label="#local.percent# percent covered">
			<div><span><b>#local.percent#%</b><br><small>covered</small></span></div>
		</div>
		<div class="min-w-0">
			<h2 id="tb-coverage-title" class="h6 mb-1 d-flex align-items-center gap-2">
				<svg class="tb-icon" aria-hidden="true"><use href="##i-graph-up-arrow"/></svg> Code coverage
				<cfif len( local.data.provider ?: "" )><span class="badge text-bg-secondary fw-normal">#encodeForHtml( local.data.provider )#</span></cfif>
			</h2>
			<div class="progress-stacked cv-stack mb-2">
				<div class="progress" style="width:#local.percent#%"><div class="progress-bar cv-fill-#local.tone#"></div></div>
				<div class="progress" style="width:#100 - local.percent#%"><div class="progress-bar cv-rest"></div></div>
			</div>
			<div class="d-flex flex-wrap gap-2 align-items-center">
				<span class="small text-body-secondary tb-num">#numberFormat( local.stats.totalCoveredLines )# of #numberFormat( local.stats.totalExecutableLines )# lines &middot; #local.stats.numFiles# files</span>
				<cfif local.hasBranches>
					<span class="small text-body-secondary tb-num">#numberFormat( local.stats.totalCoveredBranches )# of #numberFormat( local.stats.totalBranches )# branches (#numberFormat( local.stats.percBranchCoverage * 100, "9.9" )#%)</span>
				</cfif>
				<span class="tb-chip tb-chip--plain"><span class="cv-dot cv-fill-good"></span> #local.counts.good# at #local.good#%+</span>
				<span class="tb-chip tb-chip--plain"><span class="cv-dot cv-fill-mid"></span> #local.counts.mid# mid</span>
				<span class="tb-chip tb-chip--plain"><span class="cv-dot cv-fill-bad"></span> #local.counts.bad# at #local.bad#% or below</span>
			</div>
		</div>
		<div class="d-flex flex-column gap-2">
			<cfif len( local.browserURL )>
				<a class="btn btn-primary btn-sm" href="#encodeForHtml( local.browserURL )#" target="_blank" rel="noopener">
					<svg class="tb-icon" aria-hidden="true"><use href="##i-box-arrow-up-right"/></svg> Open coverage browser
				</a>
			</cfif>
			<button type="button" class="btn btn-outline-secondary btn-sm" @click="coverageOpen = !coverageOpen" :aria-expanded="coverageOpen" aria-controls="tb-coverage-details">
				<svg class="tb-icon tb-chevron" :class="{ 'tb-chevron--open': coverageOpen }" aria-hidden="true"><use href="##i-chevron-right"/></svg> Details
			</button>
		</div>
	</div>

	<div id="tb-coverage-details" class="cv-details" x-show="coverageOpen" x-cloak>
		<cfif arrayLen( local.reports )>
			<div class="d-flex flex-wrap gap-2 mb-3">
				<cfloop array="#local.reports#" item="local.report">
					<span class="cv-rep" title="#encodeForHtml( local.report.label )#"><svg class="tb-icon" aria-hidden="true"><use href="##i-#local.report.icon#"/></svg> #encodeForHtml( local.report.label )#: #encodeForHtml( local.report.path )#</span>
				</cfloop>
			</div>
		</cfif>

		<div class="cv-two">
			<cfloop list="Best,Worst" item="local.kind">
				<cfset local.files = local.stats[ "qryFiles#local.kind#Coverage" ]>
				<div>
					<h3 class="h6">Files with #lCase( local.kind )# coverage</h3>
					<cfloop query="local.files">
						<cfset local.filePercent = numberFormat( local.files.percCoverage * 100, "9.9" )>
						<cfset local.fileTone    = local.browser.percentToTone( local.filePercent )>
						<div class="cv-li">
							<span class="tb-mono">#encodeForHtml( replaceNoCase( local.files.filePath, local.options.pathToCapture, "" ) )#</span>
							<cfif len( local.files.compileError )><span class="badge text-bg-danger">Failed to compile</span></cfif>
							<div class="progress cv-bar"><div class="progress-bar cv-fill-#local.fileTone#" style="width:#local.filePercent#%"></div></div>
							<strong class="cv-#local.fileTone# tb-num cv-li__pct">#local.filePercent#%</strong>
						</div>
					</cfloop>
				</div>
			</cfloop>
		</div>
		<p class="small text-body-secondary mt-3 mb-0">
			Thresholds <strong>#local.bad#</strong> and <strong>#local.good#</strong> come from the <code>coverageThresholds</code> option. The colors and chips follow them.
		</p>
	</div>
</section>
</cfoutput>
