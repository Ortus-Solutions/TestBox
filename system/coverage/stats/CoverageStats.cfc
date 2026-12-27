/**
 * ********************************************************************************
 * Copyright Ortus Solutions, Corp
 * www.ortussolutions.com
 * ********************************************************************************
 * I turn a query of coverage data into stats
 */
component accessors=true {

	function init(){
		return this;
	}

	/**
	 *
	 * @qryCoverageData A query object containing coverage data
	 * @unmeasured      The paths of the files with no figures, which are left out of the best and worst files
	 *
	 * @return struct of stats
	 */
	struct function generateStats( required query qryCoverageData, struct unmeasured = {} ){
		var stats = {
			numFiles              : qryCoverageData.recordCount,
			percTotalCoverage     : 0,
			totalExecutableLines  : 0,
			totalCoveredLines     : 0,
			// Branch figures, filled in when the coverage provider can tell which branches ran
			hasBranchCoverage     : false,
			totalBranches         : 0,
			totalCoveredBranches  : 0,
			percBranchCoverage    : 0,
			qryFilesWorstCoverage : "",
			qryFilesBestCoverage  : ""
		};

		var hasBranchColumns = listFindNoCase( qryCoverageData.columnList, "numBranches" ) > 0;
		var branchColumns    = hasBranchColumns ? ", numBranches, numCoveredBranches" : "";

		// A provider of its own may not report compile errors
		var errorColumn = listFindNoCase( qryCoverageData.columnList, "compileError" ) ? "compileError" : "'' AS compileError";

		// Remove the lineData and branchData columns so they don't confuse the QofQ engine.
		var qryData = queryExecute(
			"
			SELECT filePath, relativeFilePath, filePathHash, numLines, numCoveredLines, numExecutableLines, percCoverage, #errorColumn##branchColumns#
			FROM qryCoverageData
			",
			{},
			{ dbtype : "query" }
		);

		// Get totals across all files
		var qryPerc = queryExecute(
			"
			SELECT	sum( numCoveredLines ) as sumCoveredLines ,
					sum( numExecutableLines ) as sumExecutableLines
			FROM qryData
			",
			{},
			{ dbtype : "query" }
		);

		if ( qryPerc.recordCount ) {
			stats.totalExecutableLines += val( qryPerc.sumExecutableLines );
			stats.totalCoveredLines += val( qryPerc.sumCoveredLines );
		}

		if ( hasBranchColumns ) {
			for ( var row in qryData ) {
				stats.totalBranches += val( row.numBranches );
				stats.totalCoveredBranches += val( row.numCoveredBranches );
			}
			stats.hasBranchCoverage = stats.totalBranches > 0;
			if ( stats.hasBranchCoverage ) {
				stats.percBranchCoverage = stats.totalCoveredBranches / stats.totalBranches;
			}
		}

		// Avoid divide-by-zero errors on the % calculation
		if ( stats.totalExecutableLines ) {
			stats.percTotalCoverage = stats.totalCoveredLines / stats.totalExecutableLines;
		}

		// A file with no figures is neither good nor bad
		var unmeasuredHashes = [ "-" ];
		for ( var row in qryData ) {
			if ( structKeyExists( arguments.unmeasured, row.filePath ) ) {
				arrayAppend( unmeasuredHashes, row.filePathHash );
			}
		}
		var skipped = "'" & arrayToList( unmeasuredHashes, "','" ) & "'";

		// Get files with best coverage
		var qryBest = queryExecute(
			"
			SELECT *
			FROM qryData
			WHERE percCoverage > 0
				AND filePathHash NOT IN ( #preserveSingleQuotes( skipped )# )
			ORDER BY percCoverage DESC, filePath
			",
			{},
			{ dbtype : "query", maxRows : 10 }
		);

		stats.qryFilesBestCoverage = qryBest;

		var listBestFilePathHashes = "'" & valueList( qryBest.filePathHash, "','" ) & "'";

		// Get files with worst coverage (exclude files already listed under "best" coverage)
		var qryWorst = queryExecute(
			"
			SELECT *
			FROM qryData
			WHERE filePathHash NOT IN ( #preserveSingleQuotes( listBestFilePathHashes )# )
				AND filePathHash NOT IN ( #preserveSingleQuotes( skipped )# )
				AND percCoverage < 1
			ORDER BY percCoverage ASC, filePath
			",
			{},
			{ dbtype : "query", maxRows : 10 }
		);

		stats.qryFilesWorstCoverage = qryWorst;

		return stats;
	}

}
