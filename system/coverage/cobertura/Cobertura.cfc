/**
 * ********************************************************************************
 * Copyright Ortus Solutions, Corp
 * www.ortussolutions.com
 * ********************************************************************************
 * I turn a query of coverage data into a Cobertura XML document, the coverage format read by most CI
 * coverage reporters and code quality services. I build the document as text so it is identical on
 * every engine.
 */
component accessors=true {

	/**
	 * The absolute path the file paths in the coverage data are relative to
	 */
	property name="sourceRoot" default="";

	function init(){
		variables.out = [];

		return this;
	}

	/**
	 *
	 * @qryCoverageData A query object containing coverage data
	 * @XMLOutputPath   Full path to write XML file to
	 *
	 * @return generated XML string
	 */
	string function generateXML( required query qryCoverageData, string XMLOutputPath = "" ){
		var stats = getStats( qryCoverageData );

		variables.out = [];
		emit( "<?xml version=""1.0"" encoding=""UTF-8""?>" );

		var rateAttrs   = "line-rate=""#stats.lineRate#"" branch-rate=""#stats.branchRate#""";
		var countAttrs  = "lines-covered=""#stats.covered#"" lines-valid=""#stats.valid#""";
		var branchAttrs = "branches-covered=""#stats.branchesCovered#"" branches-valid=""#stats.branchesValid#""";
		var epoch       = createDate( 1970, 1, 1 );
		var utcNow      = dateConvert( "local2utc", now() );
		var stamp       = dateDiff( "s", epoch, utcNow );
		emit( "<coverage #rateAttrs# #countAttrs# #branchAttrs# complexity=""0"" version=""1.0"" timestamp=""#stamp#"">" );
		emit( "<sources>" );
		emit( "<source>#xmlFormat( len( getSourceRoot() ) ? getSourceRoot() : "." )#</source>" );
		emit( "</sources>" );
		emit( "<packages>" );
		writePackages( qryCoverageData );
		emit( "</packages>" );
		emit( "</coverage>" );

		var xml = arrayToList( variables.out, chr( 10 ) );

		// If there is an output path, write it to a file
		if ( len( arguments.XMLOutputPath ) ) {
			makeFolder( arguments.XMLOutputPath );
			fileWrite( arguments.XMLOutputPath, xml );
		}

		return xml;
	}

	/**
	 * Create the folder of a file path, with its parents, when it does not exist yet
	 */
	private function makeFolder( required string filePath ){
		// One argument only: Adobe 2023 takes no more. The parents are created too.
		var folder = getDirectoryFromPath( arguments.filePath );
		if ( len( folder ) && !directoryExists( folder ) ) {
			directoryCreate( folder );
		}
	}

	/**
	 * Write every package, in name order
	 */
	private function writePackages( required query qryCoverageData ){
		var packages = groupByPackage( qryCoverageData );
		var names    = structKeyArray( packages );

		arraySort( names, "text" );
		for ( var name in names ) {
			writePackage( name, packages[ name ] );
		}
	}

	/**
	 * Write one package and the classes (files) in it
	 */
	private function writePackage( required string name, required array rows ){
		var stats = getRowsStats( arguments.rows );
		var attrs = "name=""#xmlFormat( arguments.name )#"" line-rate=""#stats.lineRate#""";

		// Files without executable lines have nothing to report
		var withLines = [];
		for ( var row in arguments.rows ) {
			if ( arrayLen( sortedLines( row.lineData ) ) ) {
				arrayAppend( withLines, row );
			}
		}
		if ( !arrayLen( withLines ) ) {
			return;
		}

		emit( "<package #attrs# branch-rate=""#stats.branchRate#"" complexity=""0"">" );
		emit( "<classes>" );
		for ( var row in withLines ) {
			writeClass( row );
		}
		emit( "</classes>" );
		emit( "</package>" );
	}

	/**
	 * Write one file as a class with a line entry for every executable line
	 */
	private function writeClass( required row ){
		var source   = arguments.row.relativeFilePath;
		var path     = replace( source, "\", "/", "all" );
		var fileName = listLast( path, "/" );
		var attrs    = "name=""#xmlFormat( fileName )#"" filename=""#xmlFormat( path )#""";
		var branches = getBranchData( arguments.row );
		var rate     = "line-rate=""#toRate( arguments.row.percCoverage )#"" branch-rate=""#getBranchRate( arguments.row )#""";

		emit( "<class #attrs# #rate# complexity=""0"">" );
		var lines = [];
		for ( var entry in sortedLines( arguments.row.lineData ) ) {
			arrayAppend( lines, getLineElement( entry, branches ) );
		}

		// One method per file keeps consumers that expect methods happy
		emit( "<methods>" );
		if ( arrayLen( lines ) ) {
			emit( "<method name=""file"" signature=""()"" #rate# complexity=""0"">" );
			emit( "<lines>" );
			emitAll( lines );
			emit( "</lines>" );
			emit( "</method>" );
		}
		emit( "</methods>" );
		emit( "<lines>" );
		emitAll( lines );
		emit( "</lines>" );
		emit( "</class>" );
	}

	/**
	 * The lines of a file as an array of { line, hits } in line order
	 */
	private array function sortedLines( required lineData ){
		var lines = [];

		for ( var lineNumber in arguments.lineData ) {
			var value = arguments.lineData[ lineNumber ];
			var hits  = value > 0 ? int( value ) : 0;
			var entry = { line : val( lineNumber ), hits : hits };
			arrayAppend( lines, entry );
		}
		arraySort( lines, function( a, b ){
			return sgn( a.line - b.line );
		} );

		return lines;
	}

	/**
	 * The line element. A line that holds a decision reports its branches: how many ran, and one
	 * condition per arm.
	 */
	private string function getLineElement( required struct entry, required struct branches ){
		var key = toString( arguments.entry.line );
		if ( !structKeyExists( arguments.branches, key ) ) {
			return "<line number=""#arguments.entry.line#"" hits=""#arguments.entry.hits#"" branch=""false""/>";
		}

		var branch     = arguments.branches[ key ];
		var coverage   = "#int( toRate( branch.covered / branch.total ) * 100 )#% (#branch.covered#/#branch.total#)";
		var conditions = [];
		var number     = 0;
		for ( var arm in branch.arms ) {
			// Built apart: Adobe cannot compile the ternary in a string that is an argument
			var rate      = arm.hits > 0 ? 100 : 0;
			var condition = "<condition number=""#number#"" type=""jump"" coverage=""#rate#%""/>";
			arrayAppend( conditions, condition );
			number++;
		}

		return "<line number=""#arguments.entry.line#"" hits=""#arguments.entry.hits#"" branch=""true"" condition-coverage=""#coverage#""><conditions>#arrayToList( conditions, "" )#</conditions></line>";
	}

	/**
	 * The branch data of a file, an empty struct when the data has no branch figures
	 */
	private struct function getBranchData( required row ){
		if ( !structKeyExists( arguments.row, "branchData" ) || isNull( arguments.row.branchData ) ) {
			return {};
		}
		return arguments.row.branchData;
	}

	/**
	 * The rate of branches that ran in a file, 0 when it has no branches
	 */
	private numeric function getBranchRate( required row ){
		var counts = getBranchCounts( arguments.row );
		return counts.valid ? toRate( counts.covered / counts.valid ) : 0;
	}

	/**
	 * Covered and total branches of a file
	 */
	private struct function getBranchCounts( required row ){
		if ( !structKeyExists( arguments.row, "numBranches" ) ) {
			return { covered : 0, valid : 0 };
		}
		return {
			covered : val( arguments.row.numCoveredBranches ),
			valid   : val( arguments.row.numBranches )
		};
	}

	/**
	 * Group the file rows by the package (folder) they live in
	 */
	private struct function groupByPackage( required query qryCoverageData ){
		var packages = {};

		for ( var row in arguments.qryCoverageData ) {
			var name = getPackageName( row.relativeFilePath );
			if ( !structKeyExists( packages, name ) ) {
				packages[ name ] = [];
			}
			arrayAppend( packages[ name ], row );
		}

		return packages;
	}

	/**
	 * The package name of a file is its folder with dots, or a dot for files in the root
	 */
	private string function getPackageName( required string path ){
		var clean = replace( arguments.path, "\", "/", "all" );
		var parts = listToArray( clean, "/" );

		if ( arrayLen( parts ) < 2 ) {
			return ".";
		}

		arrayDeleteAt( parts, arrayLen( parts ) );

		return arrayToList( parts, "." );
	}

	/**
	 * Totals across all the files
	 */
	private struct function getStats( required query qryCoverageData ){
		var rows = [];

		for ( var row in arguments.qryCoverageData ) {
			arrayAppend( rows, row );
		}

		return getRowsStats( rows );
	}

	/**
	 * Covered, executable and rate for a set of file rows
	 */
	private struct function getRowsStats( required array rows ){
		var stats = {
			covered         : 0,
			valid           : 0,
			lineRate        : 1,
			branchesCovered : 0,
			branchesValid   : 0,
			branchRate      : 0
		};

		for ( var row in arguments.rows ) {
			stats.covered = stats.covered + row.numCoveredLines;
			stats.valid   = stats.valid + row.numExecutableLines;

			var counts = getBranchCounts( row );
			stats.branchesCovered += counts.covered;
			stats.branchesValid += counts.valid;
		}

		if ( stats.branchesValid ) {
			stats.branchRate = toRate( stats.branchesCovered / stats.branchesValid );
		}

		if ( stats.valid ) {
			stats.lineRate = toRate( stats.covered / stats.valid );
		}

		return stats;
	}

	/**
	 * A rate between 0 and 1 with four decimals
	 */
	private numeric function toRate( required numeric value ){
		return round( arguments.value * 10000 ) / 10000;
	}

	/**
	 * Add a line to the document
	 */
	private function emitAll( required array texts ){
		for ( var text in arguments.texts ) {
			emit( text );
		}
	}

	private function emit( required string text ){
		arrayAppend( variables.out, arguments.text );
	}

}
