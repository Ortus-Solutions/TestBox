<cfscript>
	groups = groupByFolder( qryCoverageData )
	counts = toneCounts( qryCoverageData )
	total  = numberFormat( stats.percTotalCoverage * 100, "9.9" )
	tone   = percentToTone( total )
	good   = variables.coverageTresholds.good
	bad    = variables.coverageTresholds.bad
	hasBranches = stats.hasBranchCoverage ?: false
	analysisText = analysisLine( variables.analysis.info ?: {} )
	analysisNote = analysisNotes( variables.analysis.info ?: {} )
	leftOut      = notMeasuredFiles( qryCoverageData )
	unmeasured   = qryCoverageData.recordCount - counts.good - counts.mid - counts.bad
</cfscript>
<cfoutput>
<!DOCTYPE html>
<html lang="en" data-bs-theme="light">
<head>
	<cfinclude template="head.cfm">
	<title>Code Coverage | TestBox</title>
</head>
<body>
	#asset( "vendor/icons.svg" )#
	<main class="container-xl tb-report">
		<cfset headerBack = "">
		<cfinclude template="header.cfm">

		<section class="cv-hero cv-#tone#">
			<div class="cv-ring" style="--p:#total#">
				<div><span><b>#total#%</b><br><small>covered</small></span></div>
			</div>
			<div class="min-w-0">
				<div class="d-flex flex-wrap align-items-baseline gap-2 mb-2">
					<h1 class="h4 mb-0 text-body">Project coverage</h1>
					<span class="text-body-secondary small tb-num">
						#numberFormat( stats.totalCoveredLines )# of #numberFormat( stats.totalExecutableLines )# executable lines across #stats.numFiles# files
					</span>
					<cfif hasBranches>
						<span class="text-body-secondary small tb-num">
							&middot; #numberFormat( stats.totalCoveredBranches )# of #numberFormat( stats.totalBranches )# branches (#numberFormat( stats.percBranchCoverage * 100, "9.9" )#%)
						</span>
					</cfif>
				</div>
				<div class="progress-stacked cv-stack mb-3">
					<div class="progress" style="width:#total#%"><div class="progress-bar cv-fill-#tone#"></div></div>
					<div class="progress" style="width:#100 - total#%"><div class="progress-bar cv-rest"></div></div>
				</div>
				<div class="d-flex flex-wrap gap-2">
					<span class="tb-chip tb-chip--plain"><span class="cv-dot cv-fill-good"></span> #counts.good# files at #good#%+</span>
					<span class="tb-chip tb-chip--plain"><span class="cv-dot cv-fill-mid"></span> #counts.mid# files #bad# to #good#%</span>
					<span class="tb-chip tb-chip--plain"><span class="cv-dot cv-fill-bad"></span> #counts.bad# files at #bad#% or below</span>
					<cfif unmeasured><span class="tb-chip tb-chip--plain">#unmeasured# not measured</span></cfif>
				</div>
			</div>
		</section>

		<cfif len( analysisText ) OR arrayLen( leftOut ) OR arrayLen( analysisNote )>
			<div class="cv-note small text-body-secondary mb-3">
				<cfif len( analysisText )><div class="cv-analysis">#encodeForHtml( analysisText )#</div></cfif>
				<cfif arrayLen( analysisNote )>
					<details class="cv-analysis-notes">
						<summary>How the figures are counted (#arrayLen( analysisNote )#)</summary>
						<ul>
							<cfloop array="#analysisNote#" item="note"><li>#encodeForHtml( note )#</li></cfloop>
						</ul>
					</details>
				</cfif>
				<cfif arrayLen( leftOut )>
					<details class="cv-left-out">
						<summary>Left out of the branch figures in #arrayLen( leftOut )# #arrayLen( leftOut ) == 1 ? "file" : "files"#</summary>
						<ul>
							<cfloop array="#leftOut#" item="left">
								<li><a href="#encodeForHtml( left.file )#.html">#encodeForHtml( left.file )#</a>:
									#encodeForHtml( notMeasuredText( left.entries ) )#
								</li>
							</cfloop>
						</ul>
					</details>
				</cfif>
			</div>
		</cfif>

		<div class="tb-toolbar d-flex flex-wrap align-items-center gap-2 mb-3">
			<div class="tb-search">
				<svg class="tb-icon" aria-hidden="true"><use href="##i-search"/></svg>
				<input id="cv-q" type="search" class="form-control form-control-sm" placeholder="Filter files..." aria-label="Filter files">
			</div>
			<div class="btn-group btn-group-sm" id="cv-levels" role="group" aria-label="Filter by coverage level">
				<button type="button" class="btn btn-outline-secondary active" data-f="all">All</button>
				<button type="button" class="btn btn-outline-secondary" data-f="bad">#bad#% or below</button>
				<button type="button" class="btn btn-outline-secondary" data-f="mid">#bad# to #good#%</button>
				<button type="button" class="btn btn-outline-secondary" data-f="good">#good#%+</button>
			</div>
			<button type="button" class="btn btn-sm btn-outline-secondary" id="cv-expand"><svg class="tb-icon" aria-hidden="true"><use href="##i-arrows-expand"/></svg> Expand all</button>
			<button type="button" class="btn btn-sm btn-outline-secondary" id="cv-collapse"><svg class="tb-icon" aria-hidden="true"><use href="##i-arrows-collapse"/></svg> Collapse all</button>
			<span class="small text-body-secondary d-none d-md-inline"><span class="tb-kbd">/</span> filter</span>
		</div>

		<div class="cv-card">
			<table class="cv-table">
				<cfloop array="#groups#" item="group">
					<tbody class="cv-group" data-open="1">
						<tr class="cv-folder">
							<td colspan="2">
								<svg class="tb-icon cv-chev" aria-hidden="true"><use href="##i-chevron-down"/></svg>
								<svg class="tb-icon text-body-secondary" aria-hidden="true"><use href="##i-layers"/></svg>
								<strong>#encodeForHtml( group.folder == "." ? "(root)" : group.folder )#</strong>
								<span class="text-body-secondary small ms-1">#arrayLen( group.files )# #arrayLen( group.files ) == 1 ? "file" : "files"#</span>
							</td>
							<td class="text-end cv-num">#numberFormat( group.covered )# / #numberFormat( group.valid )#</td>
							<cfif hasBranches><td class="text-end cv-num" title="Branches">#numberFormat( group.branchCovered )# / #numberFormat( group.branchValid )# br.</td></cfif>
							<td class="cv-pct cv-#group.tone#">#group.measured ? numberFormat( group.percent, "9.9" ) & "%" : "not measured"#</td>
						</tr>
						<cfloop array="#group.files#" item="file">
							<cfset fileTone = file.measured ? percentToTone( file.percent ) : "none">
							<tr class="cv-file" data-name="#encodeForHtml( lCase( file.path ) )#" data-tone="#fileTone#">
								<td class="cv-name">
									<a href="#encodeForHtml( file.path )#.html">#encodeForHtml( file.name )#</a>
									<cfif len( file.compileError )>
										<span class="badge text-bg-danger ms-1" title="#encodeForHtml( file.compileError )#">Failed to compile</span>
									</cfif>
								</td>
								<td class="cv-barcell">
									<cfif file.measured><div class="progress cv-bar"><div class="progress-bar cv-fill-#fileTone#" style="width:#numberFormat( file.percent, "9.9" )#%"></div></div></cfif>
								</td>
								<td class="text-end cv-num">#numberFormat( file.covered )# / #numberFormat( file.valid )#</td>
								<cfif hasBranches><td class="text-end cv-num" title="Branches">#file.branchValid ? "#numberFormat( file.branchCovered )# / #numberFormat( file.branchValid )# br." : ""#</td></cfif>
								<td class="cv-pct cv-#fileTone#">#file.measured ? numberFormat( file.percent, "9.9" ) & "%" : "not measured"#</td>
							</tr>
						</cfloop>
					</tbody>
				</cfloop>
			</table>
		</div>
	</main>
	<cfinclude template="browser.js.cfm">
</body>
</html>
</cfoutput>
