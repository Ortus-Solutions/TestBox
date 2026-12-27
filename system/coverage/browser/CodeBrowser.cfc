/**
 * ********************************************************************************
 * Copyright Ortus Solutions, Corp
 * www.ortussolutions.com
 * ********************************************************************************
 * I generate a code browser to see file-level coverage statistics
 */
component accessors=true {

	// Location of all assets in TestBox
	variables.ASSETS_DIR = expandPath( "/testbox/system/reports/assets" );

	/**
	 * Constructor
	 *
	 * @coverageTresholds Options for threshold
	 */
	function init( required struct coverageTresholds ){
		variables.analysis          = {};
		variables.streamBuilder     = new testbox.system.modules.cbstreams.models.StreamBuilder();
		variables.coverageTresholds = arguments.coverageTresholds;

		// Fill in anything missing so the colors and chips always have a good and a bad mark
		if ( !structKeyExists( variables.coverageTresholds, "good" ) ) {
			variables.coverageTresholds.good = 85;
		}
		if ( !structKeyExists( variables.coverageTresholds, "bad" ) ) {
			variables.coverageTresholds.bad = 50;
		}

		return this;
	}

	/**
	 *                   CoverageGenerator.getAnalysisInfo() and getBranchesNotMeasured(). What was left out is shown on the index and
	 *                   on the page of the file.
	 *
	 * @qryCoverageData  A query object containing coverage data
	 * @stats            A struct of overview stats
	 * @browserOutputDir Generation folder for code browser
	 * @analysis         What the provider says about its analysis: { info, notMeasured, partial, unmeasured }, see
	 */
	function generateBrowser(
		required query qryCoverageData,
		required struct stats,
		required string browserOutputDir,
		struct analysis = {}
	){
		variables.analysis = arguments.analysis;

		// wipe old files
		if ( directoryExists( browserOutputDir ) ) {
			try {
				directoryDelete( browserOutputDir, true );
			} catch ( Any e ) {
				// Windows can get cranky if explorer or something has a lock on a folder while you try to delete
				rethrow;
			}
		}

		// Create it fresh
		if ( !directoryExists( browserOutputDir ) ) {
			directoryCreate( browserOutputDir );
		}

		// Create index. Every page is self contained, assets are inlined so the browser works offline
		savecontent variable="local.index" {
			include "templates/index.cfm";
		}
		fileWrite( browserOutputDir & "/index.html", local.index );

		// Create directory skeletons
		var dataStream = variables.streamBuilder
			.new()
			.rangeClosed( 1, qryCoverageData.recordcount )
			.map( function( index ){
				return qryCoverageData.getRow( index );
			} )
			.peek( function( item ){
				var theContainerDirectory = getDirectoryFromPath( "#browserOutputDir & item.relativeFilePath#" );

				if ( !directoryExists( theContainerDirectory ) ) {
					directoryCreate( theContainerDirectory );
				}
			} )
			.toArray();

		// Created individual files now that skeleton is online
		var fileStream = variables.streamBuilder.new( dataStream );

		// Don't use parallel if in Adobe, it sucks!
		// The page templates keep what they assign in the local scope of their closure (local.x): an unscoped
		// assignment would live in this component's variables scope, shared by the threads.
		if ( server.keyExists( "lucee" ) ) {
			fileStream.parallel();
		}

		fileStream.forEach( function( fileData ){
			// Coverage files are named after "real" files
			var theFile = "#browserOutputDir & fileData.relativeFilePath#.html";

			var percentage     = numberFormat( fileData.percCoverage * 100, "9.9" );
			var fileContents   = fileRead( fileData.filePath );
			var levelsFromRoot = fileData.relativeFilePath.listLen( "/" );
			var relPathToRoot  = repeatString( "../", levelsFromRoot - 1 );
			var language       = languageFor( fileData.relativeFilePath );
			var lineHits       = lineHitsFor( fileData.lineData );
			var branchHits     = branchHitsFor( structKeyExists( fileData, "branchData" ) ? fileData.branchData : {} );

			savecontent variable="local.fileTemplate" {
				include "templates/file.cfm";
			}

			fileWrite( theFile, local.fileTemplate );
		} );
	}

	/**
	 * visually reward or shame the user
	 * TODO: add more variations of color
	 *
	 * @percentage The percentage to get a color on
	 */
	function percentToContextualClass( required percentage ){
		percentage = percentage;
		if ( percentage > variables.coverageTresholds.bad && percentage < variables.coverageTresholds.good ) {
			return "warning";
		} else if ( percentage >= variables.coverageTresholds.good ) {
			return "success";
		} else if ( percentage <= variables.coverageTresholds.bad ) {
			return "danger";
		}
	}

	/**
	 * Tone for a percentage: good, mid or bad. Drives the ring, bars, chips and filters.
	 *
	 * @percentage The percentage to get a tone on
	 */
	function percentToTone( required numeric percentage ){
		if ( arguments.percentage >= variables.coverageTresholds.good ) {
			return "good";
		}
		if ( arguments.percentage > variables.coverageTresholds.bad ) {
			return "mid";
		}
		return "bad";
	}

	/**
	 * Group coverage rows by folder, with a covered and valid roll up for each folder.
	 * Folders sort by name, the root folder first, and files sort by lowest coverage first.
	 *
	 * Each group is a struct of folder, files, covered, valid, percent and tone.
	 *
	 * @qryCoverageData The coverage query
	 */
	array function groupByFolder( required query qryCoverageData ){
		var byFolder = {};

		for ( var row in arguments.qryCoverageData ) {
			var folder = getDirectoryFromPath( row.relativeFilePath );
			folder     = reReplace( folder, "/+$", "" );
			if ( !len( folder ) ) {
				folder = ".";
			}
			if ( !structKeyExists( byFolder, folder ) ) {
				byFolder[ folder ] = {
					"folder"        : folder,
					"files"         : [],
					"covered"       : 0,
					"valid"         : 0,
					"branchCovered" : 0,
					"branchValid"   : 0
				};
			}
			var group = byFolder[ folder ];
			arrayAppend(
				group.files,
				{
					"path"          : row.relativeFilePath,
					"name"          : listLast( row.relativeFilePath, "/" ),
					"covered"       : row.numCoveredLines,
					"valid"         : row.numExecutableLines,
					"branchCovered" : structKeyExists( row, "numCoveredBranches" ) ? val( row.numCoveredBranches ) : 0,
					"branchValid"   : structKeyExists( row, "numBranches" ) ? val( row.numBranches ) : 0,
					"percent"       : row.percCoverage * 100,
					"measured"      : !isUnmeasured( row.filePath ),
					"compileError"  : ( isNull( row.compileError ) ? "" : row.compileError )
				}
			);
			group.covered += row.numCoveredLines;
			group.valid += row.numExecutableLines;
			group.branchCovered += structKeyExists( row, "numCoveredBranches" ) ? val( row.numCoveredBranches ) : 0;
			group.branchValid += structKeyExists( row, "numBranches" ) ? val( row.numBranches ) : 0;
		}

		var folders = byFolder.keyArray();
		arraySort( folders, function( a, b ){
			if ( a == "." ) {
				return -1;
			}
			if ( b == "." ) {
				return 1;
			}
			return compareNoCase( a, b );
		} );

		var groups = [];
		for ( var folderName in folders ) {
			var thisGroup = byFolder[ folderName ];
			arraySort( thisGroup.files, function( a, b ){
				// The files with no figures come last
				if ( a.measured != b.measured ) {
					return a.measured ? -1 : 1;
				}
				if ( a.percent == b.percent ) {
					return compareNoCase( a.name, b.name );
				}
				return a.percent < b.percent ? -1 : 1;
			} );
			thisGroup.percent  = thisGroup.valid ? ( thisGroup.covered / thisGroup.valid ) * 100 : 0;
			thisGroup.tone     = percentToTone( thisGroup.percent );
			// A folder with nothing but files with no figures has none either
			thisGroup.measured = thisGroup.valid > 0 || !arrayContains(
				thisGroup.files.map( function( file ){
					return file.measured;
				} ),
				false
			);
			if ( !thisGroup.measured ) {
				thisGroup.tone = "none";
			}
			arrayAppend( groups, thisGroup );
		}

		return groups;
	}

	/**
	 * Count files by tone, for the summary chips
	 *
	 * @qryCoverageData The coverage query
	 */
	struct function toneCounts( required query qryCoverageData ){
		var counts = { "good" : 0, "mid" : 0, "bad" : 0 };
		for ( var row in arguments.qryCoverageData ) {
			if ( !isUnmeasured( row.filePath ) ) {
				counts[ percentToTone( row.percCoverage * 100 ) ]++;
			}
		}
		return counts;
	}

	/**
	 * Whether a file has no figures at all, so that there is no percentage to show for it
	 *
	 * @filePath the absolute path of the file, as the provider knows it
	 */
	boolean function isUnmeasured( required string filePath ){
		return structKeyExists( variables, "analysis" ) && structKeyExists( variables.analysis, "unmeasured" ) && structKeyExists(
			variables.analysis.unmeasured,
			arguments.filePath
		);
	}

	/**
	 * The Prism language to highlight a file with, by extension
	 *
	 * @relativeFilePath The file path
	 */
	string function languageFor( required string relativeFilePath ){
		var extension = listLast( arguments.relativeFilePath, "." );
		if ( listFindNoCase( "bx,bxs,bxm", extension ) ) {
			return "boxlang";
		}
		return "cfscript";
	}

	/**
	 * Why a line or an expression is left out of the branch figures, in words.
	 *
	 * @reason a reason of getBranchesNotMeasured(), or of the expressionsReason of the analysis
	 */
	string function notMeasuredReason( required string reason ){
		switch ( arguments.reason ) {
			case "jump-count-mismatch":
				return "the compiled code has other jumps than the source shows, so its branches are not counted";
			case "string-expression":
				return "an expression inside a string is not measured";
			case "analysis-failed":
				return "the source could not be analysed";
			case "not-probed":
				return "the agent could not add its probes to this page, so some of its expressions are not measured";
			case "expression-too-long":
				return "an expression has too many logical operators to be measured";
			case "recorder-blocked":
				return "the pages of this Lucee cannot load the recorder";
			case "not-instrumented":
				return "the page was compiled before the agent started, or it records nothing";
			case "compile-error":
				return "the page does not compile";
			case "pseudo-constructor":
				return "statements outside a function are not recorded by this agent";
			case "agent-not-started-with-expressions":
				return "the agent was not started with =expressions";
			case "bundle-mode":
				return "the OSGi bundle does not count expressions, use the agent";
			case "no-agent":
				return "no agent is running";
			case "engine-without-ast":
				return "this Lucee cannot parse a source file";
			case "stale-source":
				return "the file changed after it was measured, so it has no figures";
			case "analysis-refused":
				return "the analysis could not read this file (it is outside of the captured folder, or this lucee-coverage build rejects it), so only its lines are counted";
			case "page-unavailable":
				return "the page could not be read for the analysis, so it has no figures";
			case "analysis-cannot-measure":
				return "the lucee-coverage analysis cannot measure branches on this engine";
			case "analysis-not-mapped":
				return "branches need the lucee-coverage analysis: map /luceecoverage to its cfml folder";
		}
		return arguments.reason;
	}

	/**
	 * One line on where the branch figures come from, "branch analysis: java, Lucee 8.0.0.310, lucee-coverage 1.2",
	 * with why expressions are not counted when they are not. Empty when the provider told nothing.
	 *
	 * @info the analysis info of the provider, see CoverageGenerator.getAnalysisInfo()
	 */
	string function analysisLine( required struct info ){
		if ( structIsEmpty( arguments.info ) ) {
			return "";
		}
		var parts = [];
		if ( len( arguments.info.analysis ?: "" ) ) {
			parts.append( arguments.info.analysis );
		}
		if ( len( arguments.info.lucee ?: "" ) ) {
			parts.append( "Lucee " & arguments.info.lucee );
		}
		if ( len( arguments.info.version ?: "" ) ) {
			parts.append( ( arguments.info.provider ?: "provider" ) & " " & arguments.info.version );
		}
		if ( structKeyExists( arguments.info, "branches" ) && !arguments.info.branches ) {
			return "Line coverage only: " & notMeasuredReason( arguments.info.expressionsReason ?: "" );
		}
		var line = "Branch analysis: " & parts.toList( ", " );
		if ( structKeyExists( arguments.info, "expressions" ) && !arguments.info.expressions ) {
			line &= ". Statement branches only";
			if ( len( arguments.info.expressionsReason ?: "" ) ) {
				line &= ": " & notMeasuredReason( arguments.info.expressionsReason );
			}
		}
		if ( arrayLen( arguments.info.limits ?: [] ) ) {
			line &= ". Limits: " & arguments.info.limits.toList( ", " );
		}
		return line;
	}

	/**
	 * What the provider says about its figures that a reader should know, an array of plain sentences.
	 * Only what the provider states is said: a key it does not give adds nothing, and a quirk word it
	 * gives that I do not know is ignored (the contract says a consumer ignores an unknown word).
	 *
	 * @info the analysis info of the provider, see CoverageGenerator.getAnalysisInfo()
	 */
	array function analysisNotes( required struct info ){
		var notes = [];
		if ( structKeyExists( arguments.info, "pseudoConstructorLogged" ) && !arguments.info.pseudoConstructorLogged ) {
			notes.append( "Statements of a component outside its functions (this.x =, property, a top-level if) are not counted." );
		}
		if ( ( arguments.info.recorder ?: "ok" ) != "ok" ) {
			notes.append( "The recorder is #arguments.info.recorder#, so a file that was not recorded shows no figures." );
		}
		var quirkNotes = {
			"default-arguments-unlogged" : "A default value that is a constant has no line of its own.",
			"static-blocks-unlogged"     : "Statements in a static block are not counted.",
			"do-statement-logged"        : "The do { line of a do/while is a line of its own.",
			"do-while-not-a-decision"    : "A do/while is not listed as a decision.",
			"import-unlogged"            : "Import statements are not counted."
		};
		for ( var word in ( arguments.info.quirks ?: [] ) ) {
			if ( structKeyExists( quirkNotes, word ) ) {
				notes.append( quirkNotes[ word ] );
			}
		}
		return notes;
	}

	/**
	 * Is the hit count of a line exact? A provider that says its counts are not exact (they can be low when threads race)
	 * still has an exact "ran or not". True when the provider does not say.
	 *
	 * @info the analysis info of the provider
	 */
	boolean function hasExactCounts( required struct info ){
		return !structKeyExists( arguments.info, "exactCounts" ) || arguments.info.exactCounts;
	}

	/**
	 * What was left out of the file, an array of { line, reason, text } in line order, from the analysis the browser was given.
	 *
	 * @filePath the absolute path of the file, as the provider knows it
	 */
	array function notMeasuredFor( required string filePath ){
		var given = structKeyExists( variables, "analysis" ) ? variables.analysis : {};
		var all   = structKeyExists( given, "notMeasured" ) ? given.notMeasured : {};
		var key   = structKeyExists( all, arguments.filePath ) ? arguments.filePath : replace(
			arguments.filePath,
			"\",
			"/",
			"all"
		);
		if ( !structKeyExists( all, key ) ) {
			return [];
		}
		return all[ key ]
			.map( function( entry ){
				return {
					"line"   : entry.line,
					"reason" : entry.reason,
					"text"   : notMeasuredReason( entry.reason )
				};
			} )
			.sort( function( a, b ){
				return a.line - b.line;
			} );
	}

	/**
	 * The lines of a file where only some of the statements ran, as a JSON array of [ line, statements, notRun ] pairs.
	 *
	 * @filePath the absolute path of the file, as the provider knows it
	 */
	string function partialLinesFor( required string filePath ){
		var given = structKeyExists( variables, "analysis" ) ? variables.analysis : {};
		var all   = structKeyExists( given, "partial" ) ? given.partial : {};
		var key   = structKeyExists( all, arguments.filePath ) ? arguments.filePath : replace(
			arguments.filePath,
			"\",
			"/",
			"all"
		);
		var entries = structKeyExists( all, key ) ? all[ key ] : [];
		return serializeJSON(
			entries.map( function( entry ){
				// The fourth value: put together from several batches
				return structKeyExists( entry, "acrossBatches" ) && entry.acrossBatches
				 ? [ entry.line, entry.statements, entry.notRun, 1 ]
				 : [ entry.line, entry.statements, entry.notRun ];
			} )
		);
	}

	/**
	 * The entries of notMeasuredFor() as one sentence: "line 2, the reason; line 3, the reason".
	 *
	 * @entries the entries of one file
	 */
	string function notMeasuredText( required array entries ){
		return arguments.entries
			.map( function( entry ){
				// The contract says "line 1 stands for the file" for the reasons about a whole file
				return (
					entry.line > 1 || !listFindNoCase(
						"not-instrumented,stale-source,compile-error,page-unavailable,analysis-refused",
						entry.reason
					)
				) && entry.line > 0
				 ? "line #entry.line#, #entry.text#"
				 : entry.text;
			} )
			.toList( "; " );
	}

	/**
	 * The files of the report that have something left out: an array of { file, entries } in the order of the data.
	 *
	 * @qryCoverageData the coverage data of the report
	 */
	array function notMeasuredFiles( required query qryCoverageData ){
		var found = [];
		for ( var row in arguments.qryCoverageData ) {
			var entries = notMeasuredFor( row.filePath );
			if ( arrayLen( entries ) ) {
				found.append( { "file" : row.relativeFilePath, "entries" : entries } );
			}
		}
		return found;
	}

	/**
	 * Line hits as a JSON array of [ line, hits ] pairs. Only executable lines are present.
	 *
	 * @lineData A struct of line number to hit count
	 */
	string function lineHitsFor( required struct lineData ){
		var pairs = [];
		// Iterate with key and value together, the profiler's line data is a Java map that cannot always be read by key
		arguments.lineData.each( function( line, hits ){
			arrayAppend( pairs, [ val( line ), val( hits ) ] );
		} );
		return serializeJSON( pairs );
	}

	/**
	 * Branch figures as a JSON array of [ line, covered, total, [ [ kind, label, hits ], ... ], [ [ kind, reached, [ [ label, hits ], ... ], [ [ line1, column1, line2, column2, hits ], ... ] ], ... ] ]. Only lines that hold branches are present.
	 *
	 * @branchData A struct of line number to branch data, see CoverageGenerator.groupBranchesByLine()
	 */
	string function branchHitsFor( required struct branchData ){
		var entries = [];
		for ( var line in arguments.branchData ) {
			var branch = arguments.branchData[ line ];
			var arms   = [];
			for ( var arm in branch.arms ) {
				arrayAppend( arms, [ arm.kind, arm.label, arm.hits ] );
			}
			var decisions = [];
			for ( var decision in branch.decisions ?: [] ) {
				var decisionArms = [];
				for ( var arm in decision.arms ) {
					arrayAppend( decisionArms, [ arm.label, arm.hits ] );
				}
				var spans = [];
				for ( var span in decision.spans ?: [] ) {
					arrayAppend(
						spans,
						[
							span.from.line,
							span.from.column,
							span.to.line,
							span.to.column,
							span.hits,
							span.arm ?: ""
						]
					);
				}
				arrayAppend(
					decisions,
					[
						decision.kind,
						decision.reached,
						decisionArms,
						spans
					]
				);
			}
			arrayAppend(
				entries,
				[
					val( line ),
					branch.covered,
					branch.total,
					arms,
					decisions
				]
			);
		}
		return serializeJSON( entries );
	}

	/**
	 * The TestBox version, read from box.json so the browser does not load the whole framework
	 */
	string function getVersion(){
		try {
			return deserializeJSON( fileRead( expandPath( "/testbox/box.json" ), "utf-8" ) ).version;
		} catch ( any e ) {
			return "";
		}
	}

	/**
	 * A report asset as text, so every browser page stays one self-contained file
	 *
	 * @path The path relative to the reporter assets folder
	 */
	string function asset( required string path ){
		return fileRead( variables.ASSETS_DIR & "/" & arguments.path, "utf-8" );
	}

	/**
	 * An asset as a data URI, for images inside the self contained pages
	 *
	 * @path The path relative to the reporter assets folder
	 * @mime The mime type
	 */
	string function dataURI( required string path, string mime = "image/svg+xml" ){
		var bytes = fileReadBinary( variables.ASSETS_DIR & "/" & arguments.path );
		return "data:#arguments.mime#;base64,#toBase64( bytes )#";
	}

	/**
	 * Escape a string so it can sit inside a script tag as JSON
	 *
	 * @json The JSON string
	 */
	string function scriptSafe( required string json ){
		return json.replace( "</", "<\/", "all" );
	}

}
