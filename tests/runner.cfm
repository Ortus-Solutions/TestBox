<cfsetting enablecfOutputOnly=true>
<cfsetting showDebugOutput="false">
<!--- Executes all tests in the 'specs' folder with simple reporter by default --->
<cfparam name="url.reporter" 			default="simple">
<cfparam name="url.directory" 			default="tests.specs">
<cfparam name="url.recurse" 			default="true" type="boolean">
<cfparam name="url.bundles" 			default="">
<cfparam name="url.labels" 				default="">
<cfparam name="url.excludes" 			default="">
<cfparam name="url.reportpath" 			default="#expandPath( "/tests/results" )#">
<cfparam name="url.propertiesFilename" 	default="TEST.properties">
<cfparam name="url.propertiesSummary" 	default="false" type="boolean">
<cfparam name="url.editor" 				default="vscode">
<cfparam name="url.bundlesPattern" 		default="">

<!--- Streaming mode: streams results via Server-Sent Events (SSE) for real-time progress --->
<cfparam name="url.streaming"						default="false" type="boolean">
<cfparam name="url.dryRun"							default="false" type="boolean">

<!--- Code Coverage requires BoxLang with the code profiler enabled (BOXLANG_CODEPROFILERENABLED=true) --->
<!--- CI turns coverage on for the BoxLang jobs with TESTBOX_COVERAGE=true --->
<cfscript>
	// Look in the process env, the JVM properties and the server scope, servers differ in where they put env settings
	javaSystem  = createObject( "java", "java.lang.System" );
	envCoverage = javaSystem.getEnv( "TESTBOX_COVERAGE" );
	if ( isNull( envCoverage ) ) {
		envCoverage = javaSystem.getProperty( "TESTBOX_COVERAGE" );
	}
	if ( isNull( envCoverage ) && structKeyExists( server, "system" ) && structKeyExists( server.system, "environment" ) ) {
		envCoverage = server.system.environment[ "TESTBOX_COVERAGE" ] ?: nullValue();
	}
	if ( isNull( envCoverage ) || !isBoolean( envCoverage ) ) {
		envCoverage = "false";
	}
</cfscript>
<cfparam name="url.coverageEnabled"					default="#envCoverage#" type="boolean">
<cfparam name="url.coveragePathToCapture"			default="#expandPath( '/testbox/system/' )#">
<cfparam name="url.coverageWhitelist"				default="">
<cfparam name="url.coverageBlacklist"				default="/stubs/**,/modules/**,/coverage/**,Application.cfc,Application.bx">

<!--- FYI the "coverageBrowserOutputDir" folder will be DELETED and RECREATED each timeCoverageGenerator.cfc
	  files. Pick a blank, essentially "temp" folder somewhere. Brad may or may not have
	  learned this the hard way. Learn from his mistakes. :) --->
<cfparam name="url.coverageBrowserOutputDir"		default="#expandPath( '/tests/results/coverageReport' )#">
<cfparam name="url.coverageSonarQubeXMLOutputPath"	default="#expandPath( '/tests/results/coverage/sonar.xml' )#">
<cfparam name="url.coverageCoberturaXMLOutputPath"	default="#expandPath( '/tests/results/coverage/cobertura.xml' )#">
<cfparam name="url.coverageLcovOutputPath"			default="#expandPath( '/tests/results/coverage/lcov.info' )#">

<!--- Include the appropriate runner based on streaming mode --->
<cfif url.streaming && !url.dryRun>
	<!--- Stream results in real-time via SSE --->
	<cfinclude template="/testbox/system/runners/StreamingRunner.cfm">
<cfelse>
	<!--- Traditional batch results --->
	<cfinclude template="/testbox/system/runners/HTMLRunner.cfm">
</cfif>
