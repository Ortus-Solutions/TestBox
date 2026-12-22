<cfscript>
	missed     = fileData.numExecutableLines - fileData.numCoveredLines
	tone       = percentToTone( percentage )
	sourceJSON = scriptSafe( serializeJSON( listToArray( replace( fileContents, char( 13 ), "", "all" ), char( 10 ), true ) ) )
	hitsJSON   = scriptSafe( lineHits )
	branchJSON = scriptSafe( branchHits )
	hasBranches = ( fileData.numBranches ?: 0 ) > 0
	folder     = getDirectoryFromPath( fileData.relativeFilePath )
	hasError   = len( fileData.compileError ?: "" )
	headerBack = '<a class="btn btn-outline-secondary btn-sm" href="#relPathToRoot#index.html"><svg class="tb-icon" aria-hidden="true" style="transform:scaleX(-1)"><use href="##i-chevron-right"/></svg> All files</a>'
</cfscript>
<cfoutput>
<!DOCTYPE html>
<html lang="en" data-bs-theme="light">
<head>
	<cfinclude template="head.cfm">
	<title>#encodeForHtml( fileData.relativeFilePath )# | Code Coverage | TestBox</title>
</head>
<body>
	#asset( "vendor/icons.svg" )#
	<main class="container-xl tb-report">
		<cfinclude template="header.cfm">

		<nav class="cv-crumb mb-2 text-body-secondary" aria-label="Breadcrumb">
			<a href="#relPathToRoot#index.html">all files</a><cfloop list="#fileData.relativeFilePath#" delimiters="/" item="part" index="i"> / <cfif i == listLen( fileData.relativeFilePath, "/" )><span class="text-body">#encodeForHtml( part )#</span><cfelse>#encodeForHtml( part )#</cfif></cfloop>
		</nav>

		<section class="cv-hero cv-#tone#">
			<div class="cv-ring cv-ring--sm" style="--p:#percentage#"><div><span><b>#percentage#%</b></span></div></div>
			<div>
				<h1 class="h5 mb-1 text-body tb-mono">#encodeForHtml( listLast( fileData.relativeFilePath, "/" ) )#</h1>
				<div class="progress cv-bar mb-2 cv-bar--wide"><div class="progress-bar cv-fill-#tone#" style="width:#percentage#%"></div></div>
				<div class="d-flex flex-wrap gap-2 align-items-center">
					<span class="tb-chip tb-chip--plain tb-num">#fileData.numCoveredLines# covered</span>
					<span class="tb-chip tb-chip--plain tb-num">#missed# missed</span>
					<span class="tb-chip tb-chip--plain tb-num">#fileData.numExecutableLines# executable</span>
					<cfif hasBranches>
						<span class="tb-chip tb-chip--plain tb-num">#fileData.numCoveredBranches# of #fileData.numBranches# branches (#numberFormat( fileData.numCoveredBranches / fileData.numBranches * 100, "9.9" )#%)</span>
					</cfif>
					<cfif missed GT 0>
						<button type="button" class="btn btn-sm btn-danger ms-auto" id="cv-next">
							<svg class="tb-icon" aria-hidden="true"><use href="##i-arrow-repeat"/></svg> Next missed line <span class="tb-kbd">N</span>
						</button>
					</cfif>
				</div>
			</div>
		</section>

		<cfif hasError>
			<div class="alert alert-danger cv-error" role="alert">#encodeForHtml( fileData.compileError )#</div>
		</cfif>

		<div class="cv-legend mb-2">
			<span><span class="cv-sw cv-fill-good"></span>Covered, hit count beside the line number</span>
			<span><span class="cv-sw cv-fill-bad"></span>Never executed</span>
			<span><span class="cv-sw cv-sw--plain"></span>Not executable</span>
			<cfif hasBranches>
				<span><span class="cv-br cv-br--full">2/2</span>Branches that ran, out of the branches of the decision</span>
				<span><span class="cv-br cv-br--part">1/2</span>Some branches never ran, click for every arm</span>
				<button type="button" class="btn btn-sm btn-outline-secondary ms-auto" id="cv-branches" aria-pressed="false">Show every branch</button>
			</cfif>
		</div>
		<div class="cv-card"><pre class="cv-code" id="cv-code" aria-label="Source of #encodeForHtml( fileData.relativeFilePath )# with line coverage"></pre></div>
	</main>
	<script>#asset( "vendor/prism.min.js" )#</script>
	<script>
		window.CV = { lang: "#language#", source: #sourceJSON#, hits: #hitsJSON#, branches: #branchJSON# }
	</script>
	<cfinclude template="browser.js.cfm">
	<cfinclude template="file.js.cfm">
</body>
</html>
</cfoutput>
