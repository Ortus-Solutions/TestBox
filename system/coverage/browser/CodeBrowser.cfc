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
	 * @qryCoverageData  A query object containing coverage data
	 * @stats            A struct of overview stats
	 * @browserOutputDir Generation folder for code browser
	 */
	function generateBrowser(
		required query qryCoverageData,
		required struct stats,
		required string browserOutputDir
	){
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
				if ( a.percent == b.percent ) {
					return compareNoCase( a.name, b.name );
				}
				return a.percent < b.percent ? -1 : 1;
			} );
			thisGroup.percent = thisGroup.valid ? ( thisGroup.covered / thisGroup.valid ) * 100 : 0;
			thisGroup.tone    = percentToTone( thisGroup.percent );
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
			counts[ percentToTone( row.percCoverage * 100 ) ]++;
		}
		return counts;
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
	 * Branch figures as a JSON array of [ line, covered, total, [ [ kind, label, hits ], ... ] ]. Only lines that hold branches are present.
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
			arrayAppend(
				entries,
				[
					val( line ),
					branch.covered,
					branch.total,
					arms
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
