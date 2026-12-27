<!---
	Overview stats about the line coverage details that were captured, in the same style as the HTML reporters.
	Expects: stats, coverageData, codeBrowser and pathToCapture. The standalone coverage report shows it expanded.
 --->
<cfset local.percent = numberFormat( stats.percTotalCoverage * 100, "9.9" )>
<cfset local.tone    = codeBrowser.percentToTone( local.percent )>
<cfset local.counts  = structKeyExists( coverageData, "qryData" ) ? codeBrowser.toneCounts( coverageData.qryData ) : { good : 0, mid : 0, bad : 0 }>
<cfset local.opts    = getCoverageOptions().coverageTresholds>
<cfset local.analysisLine = structKeyExists( coverageData, "analysis" ) ? codeBrowser.analysisLine( coverageData.analysis.info ?: {} ) : "">
<cfset local.reports = []>
<cfif len( coverageData.coberturaResults )><cfset arrayAppend( local.reports, { icon : "braces", label : "Cobertura", path : coverageData.coberturaResults } )></cfif>
<cfif len( coverageData.lcovResults )><cfset arrayAppend( local.reports, { icon : "braces", label : "LCOV", path : coverageData.lcovResults } )></cfif>
<cfif len( coverageData.sonarQubeResults )><cfset arrayAppend( local.reports, { icon : "braces", label : "SonarQube", path : coverageData.sonarQubeResults } )></cfif>
<cfif len( coverageData.browserResults )><cfset arrayAppend( local.reports, { icon : "eye", label : "Browser", path : coverageData.browserResults } )></cfif>
<cfoutput>
<cfif isDefined( "stats" )>
<section class="cv-card cv-#local.tone# mb-3" id="coverageStats">
	<div class="cvc">
		<div class="cv-ring" style="--p:#local.percent#" role="img" aria-label="#local.percent# percent covered">
			<div><span><b>#local.percent#%</b><br><small>covered</small></span></div>
		</div>
		<div class="min-w-0">
			<h2 class="h6 mb-1 d-flex align-items-center gap-2">
				<svg class="tb-icon" aria-hidden="true"><use href="##i-graph-up-arrow"/></svg> Code coverage report
				<cfif len( coverageData.provider ?: "" )><span class="badge text-bg-secondary fw-normal">#encodeForHtml( coverageData.provider )#</span></cfif>
			</h2>
			<div class="progress-stacked cv-stack mb-2">
				<div class="progress" style="width:#local.percent#%"><div class="progress-bar cv-fill-#local.tone#"></div></div>
				<div class="progress" style="width:#100 - local.percent#%"><div class="progress-bar cv-rest"></div></div>
			</div>
			<cfif len( local.analysisLine )><div class="small text-body-secondary mb-1">#encodeForHtml( local.analysisLine )#</div></cfif>
			<div class="d-flex flex-wrap gap-2 align-items-center">
				<span class="small text-body-secondary tb-num">#numberFormat( stats.totalCoveredLines )# of #numberFormat( stats.totalExecutableLines )# lines &middot; #stats.numFiles# files</span>
				<span class="tb-chip tb-chip--plain"><span class="cv-dot cv-fill-good"></span> #local.counts.good# at #local.opts.good#%+</span>
				<span class="tb-chip tb-chip--plain"><span class="cv-dot cv-fill-mid"></span> #local.counts.mid# mid</span>
				<span class="tb-chip tb-chip--plain"><span class="cv-dot cv-fill-bad"></span> #local.counts.bad# at #local.opts.bad#% or below</span>
			</div>
		</div>
		<cfif len( coverageData.browserResults )>
			<div class="d-flex flex-column gap-2">
				<a class="btn btn-primary btn-sm" href="file://#( left( coverageData.browserResults, 1 ) == '/' ? '' : '/' )##encodeForHtml( coverageData.browserResults )#index.html" target="_blank" rel="noopener">
					<svg class="tb-icon" aria-hidden="true"><use href="##i-box-arrow-up-right"/></svg> Open coverage browser
				</a>
			</div>
		</cfif>
	</div>

	<div class="cv-details">
		<cfif arrayLen( local.reports )>
			<div class="d-flex flex-wrap gap-2 mb-3">
				<cfloop array="#local.reports#" item="local.report">
					<span class="cv-rep"><svg class="tb-icon" aria-hidden="true"><use href="##i-#local.report.icon#"/></svg> #encodeForHtml( local.report.label )#: #encodeForHtml( local.report.path )#</span>
				</cfloop>
			</div>
		</cfif>
		<div class="cv-two">
			<cfloop list="Best,Worst" item="local.kind">
				<cfset local.files = stats[ "qryFiles#local.kind#Coverage" ]>
				<div>
					<h3 class="h6">Files with #lCase( local.kind )# coverage</h3>
					<cfloop query="local.files">
						<cfset local.filePercent = numberFormat( local.files.percCoverage * 100, "9.9" )>
						<cfset local.fileTone    = codeBrowser.percentToTone( local.filePercent )>
						<div class="cv-li">
							<span class="tb-mono">#encodeForHtml( replaceNoCase( local.files.filePath, pathToCapture, "" ) )#</span>
							<div class="progress cv-bar"><div class="progress-bar cv-fill-#local.fileTone#" style="width:#local.filePercent#%"></div></div>
							<strong class="cv-#local.fileTone# tb-num cv-li__pct">#local.filePercent#%</strong>
						</div>
					</cfloop>
				</div>
			</cfloop>
		</div>
	</div>
</section>
</cfif>
</cfoutput>
