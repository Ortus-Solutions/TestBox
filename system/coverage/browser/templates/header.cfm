<!--- The same header the HTML reporters use: logo, version, engine and the theme switch. --->
<cfoutput>
<header class="tb-header d-flex flex-wrap align-items-center gap-2 gap-md-3 mb-3">
	<span class="d-inline-flex align-items-center">
		<img class="tb-logo tb-logo--light" alt="TestBox" src="#dataURI( 'images/testbox-logo-light.svg' )#">
		<img class="tb-logo tb-logo--dark" alt="" src="#dataURI( 'images/testbox-logo-dark.svg' )#">
	</span>
	<cfif len( getVersion() )>
		<span class="badge text-bg-primary">v#encodeForHtml( getVersion() )#</span>
	</cfif>
	<cfif structKeyExists( server, "boxlang" )>
		<span class="badge text-bg-secondary">BoxLang #encodeForHtml( server.boxlang.version )#</span>
	</cfif>
	<span class="badge text-bg-info text-dark"><svg class="tb-icon" aria-hidden="true"><use href="##i-graph-up-arrow"/></svg> Code Coverage</span>
	<div class="ms-auto d-flex flex-wrap align-items-center gap-2">
		<div class="btn-group btn-group-sm tb-theme" role="group" aria-label="Theme">
			<button type="button" class="btn btn-outline-secondary" data-t="system" title="System theme"><svg class="tb-icon" aria-hidden="true"><use href="##i-circle-half"/></svg></button>
			<button type="button" class="btn btn-outline-secondary" data-t="light" title="Light theme"><svg class="tb-icon" aria-hidden="true"><use href="##i-sun-fill"/></svg></button>
			<button type="button" class="btn btn-outline-secondary" data-t="dark" title="Dark theme"><svg class="tb-icon" aria-hidden="true"><use href="##i-moon-stars-fill"/></svg></button>
		</div>
		<cfif len( headerBack )>#headerBack#</cfif>
	</div>
</header>
</cfoutput>
