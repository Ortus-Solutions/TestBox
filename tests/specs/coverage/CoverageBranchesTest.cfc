/**
 * This tests the branch figures of the coverage data and of the coverage reports.
 */
component extends="testbox.system.BaseSpec" {

	function run(){
		// The report writers are only exercised on the engines that run the coverage specs
		if ( !structKeyExists( server, "boxlang" ) && !structKeyExists( server, "lucee" ) ) {
			return;
		}

		describe( "Branch coverage", function(){
			describe( "CoverageGenerator", function(){
				it( "reports no branch support by default", function(){
					var model = new system.coverage.data.CoverageGenerator();

					expect( model.supportsBranchCoverage() ).toBeFalse();
					expect( model.getBranchDecisions( "anything.cfc" ) ).toBeEmpty();
				} );

				it( "counts the line of a decision the provider gave no line figure for", function(){
					var folder = getTempDirectory() & createUUID() & "/";
					directoryCreate( folder );
					fileWrite(
						folder & "Calc.cfc",
						"component {" & chr( 10 ) & "a = 1" & chr( 10 ) & "else if ( b ) {}" & chr( 10 ) & "}"
					);

					var lines                     = createObject( "java", "java.util.LinkedHashMap" ).init();
					lines[ javacast( "int", 2 ) ] = 1;
					var model                     = prepareMock( new system.coverage.data.CoverageGenerator() )
						.$( "getLineMetricsMap", lines )
						.$( "supportsBranchCoverage", true )
						.$(
							"getBranchDecisions",
							[
								{
									kind : "if",
									line : 3,
									arms : [ { label : "then", hits : 1, measurable : true } ]
								}
							]
						);

					var data = model.generateData( folder );

					expect( data.numExecutableLines[ 1 ] ).toBe( 2 );
					expect( data.numCoveredLines[ 1 ] ).toBe( 2 );
					expect( structKeyExists( data.lineData[ 1 ], javacast( "int", 3 ) ) ).toBeTrue();
				} );

				it( "groups the arms of the decisions by line and leaves out the arms it cannot measure", function(){
					var model  = new system.coverage.data.CoverageGenerator();
					var byLine = model.groupBranchesByLine( [
						{
							kind : "if",
							line : 3,
							arms : [
								{ label : "then", hits : 2, measurable : true },
								{ label : "else", hits : 0, measurable : true }
							]
						},
						{
							kind : "switch",
							line : 9,
							arms : [
								{ label : "case", hits : 1, measurable : true },
								{ label : "default", hits : 0, measurable : false }
							]
						}
					] );

					expect( byLine ).toHaveLength( 2 );
					expect( byLine[ "3" ].total ).toBe( 2 );
					expect( byLine[ "3" ].covered ).toBe( 1 );
					expect( byLine[ "3" ].arms[ 2 ].label ).toBe( "else" );
					expect( byLine[ "9" ].total ).toBe( 1 );
					expect( byLine[ "9" ].covered ).toBe( 1 );
				} );

				it( "keeps the decisions of a line apart, with how often each was reached", function(){
					var model  = new system.coverage.data.CoverageGenerator();
					var byLine = model.groupBranchesByLine( [
						{
							kind    : "if",
							line    : 3,
							reached : 4,
							arms    : [
								{ label : "then", hits : 1, measurable : true },
								{ label : "else", hits : 3, measurable : true }
							]
						},
						{
							kind  : "or",
							line  : 3,
							spans : [
								{
									from : { line : 4, column : 9 },
									to   : { line : 4, column : 12 },
									hits : 0
								},
								{
									from : { line : 4, column : 15 },
									to   : { line : 4, column : 18 },
									hits : 2,
									arm  : "right"
								}
							],
							arms : [
								{ label : "left true", hits : 1, measurable : true },
								{ label : "left false", hits : 3, measurable : true }
							]
						}
					] );

					expect( byLine[ "3" ].total ).toBe( 4 );
					expect( byLine[ "3" ].decisions ).toHaveLength( 2 );
					expect( byLine[ "3" ].decisions[ 1 ].kind ).toBe( "if" );
					expect( byLine[ "3" ].decisions[ 1 ].reached ).toBe( 4 );
					expect( byLine[ "3" ].decisions[ 2 ].reached ).toBe( -1 );
					expect( byLine[ "3" ].decisions[ 2 ].arms[ 1 ].label ).toBe( "left true" );

					var json = deserializeJSON(
						new system.coverage.browser.CodeBrowser( { good : 85, bad : 50 } ).branchHitsFor( byLine )
					);
					expect( json[ 1 ][ 5 ] ).toHaveLength( 2 );
					expect( json[ 1 ][ 5 ][ 1 ] ).toBe( [ "if", 4, [ [ "then", 1 ], [ "else", 3 ] ], [] ] );
					// The parts of the source a decision tells about travel with it: line, column, line, column, hits and the arm it belongs to ("" for a tested operand)
					expect( json[ 1 ][ 5 ][ 2 ][ 4 ] ).toBe( [
						[ 4, 9, 4, 12, 0, "" ],
						[ 4, 15, 4, 18, 2, "right" ]
					] );
				} );

				it( "adds the branch figures to the coverage data of a provider that has them", function(){
					var model = prepareMock( new system.coverage.data.CoverageGenerator() );
					model.$( "getLineMetricsMap", { "1" : 1 } );
					model.$( "supportsBranchCoverage", true );
					model
						.$( "getBranchDecisions" )
						.$results( [
							{
								kind : "if",
								line : 1,
								arms : [
									{ label : "then", hits : 1, measurable : true },
									{ label : "else", hits : 0, measurable : true }
								]
							}
						] );

					var data = model.generateData( getFixtureDir(), [], [] );
					var row  = getFileRow( data, "ExecutableCode.bxm" );

					expect( data.columnList ).toInclude( "numBranches" );
					expect( row.numBranches ).toBe( 2 );
					expect( row.numCoveredBranches ).toBe( 1 );
					expect( row.branchData[ "1" ].total ).toBe( 2 );
				} );

				it( "leaves the branch figures at zero for a provider without branch support", function(){
					var model = prepareMock( new system.coverage.data.CoverageGenerator() );
					model.$( "getLineMetricsMap", { "1" : 1 } );

					var row = getFileRow( model.generateData( getFixtureDir(), [], [] ), "ExecutableCode.bxm" );

					expect( row.numBranches ).toBe( 0 );
					expect( row.numCoveredBranches ).toBe( 0 );
					expect( row.branchData ).toBeEmpty();
				} );
			} );

			describe( "reports", function(){
				beforeEach( function(){
					variables.coverage = queryNew(
						"filePath,relativeFilePath,filePathHash,numLines,lineData,percCoverage,numCoveredLines,numExecutableLines,compileError,numBranches,numCoveredBranches,branchData",
						"varchar,varchar,varchar,integer,object,decimal,integer,integer,varchar,integer,integer,object"
					);
					queryAddRow(
						variables.coverage,
						{
							filePath           : "/src/Calc.cfc",
							relativeFilePath   : "Calc.cfc",
							filePathHash       : "abc",
							numLines           : 8,
							compileError       : "",
							percCoverage       : 0.5,
							numCoveredLines    : 1,
							numExecutableLines : 2,
							numBranches        : 3,
							numCoveredBranches : 1
						}
					);
					// A Java map, like the one the providers return
					var lineData                     = createObject( "java", "java.util.LinkedHashMap" ).init();
					lineData[ javacast( "int", 3 ) ] = 2;
					lineData[ javacast( "int", 5 ) ] = 0;
					var branchData                   = structNew( "ordered" );
					branchData[ "3" ]                = {
						total   : 3,
						covered : 1,
						arms    : [
							{ kind : "switch", label : "case", hits : 2 },
							{ kind : "switch", label : "case", hits : 0 },
							{ kind : "switch", label : "default", hits : 0 }
						]
					};
					variables.coverage[ "lineData" ][ 1 ]   = lineData;
					variables.coverage[ "branchData" ][ 1 ] = branchData;

					// The same data from a provider that has no branch figures
					variables.lineOnly = queryNew(
						"filePath,relativeFilePath,filePathHash,numLines,lineData,percCoverage,numCoveredLines,numExecutableLines,compileError",
						"varchar,varchar,varchar,integer,object,decimal,integer,integer,varchar"
					);
					queryAddRow(
						variables.lineOnly,
						{
							filePath           : "/src/Calc.cfc",
							relativeFilePath   : "Calc.cfc",
							filePathHash       : "abc",
							numLines           : 8,
							compileError       : "",
							percCoverage       : 0.5,
							numCoveredLines    : 1,
							numExecutableLines : 2
						}
					);
					variables.lineOnly[ "lineData" ][ 1 ] = lineData;
				} );

				it( "writes the branch rates and the conditions of a line to the Cobertura file", function(){
					var doc = xmlParse(
						new system.coverage.cobertura.Cobertura().generateXML( variables.coverage )
					);

					expect( doc.coverage.XMLAttributes[ "branches-valid" ] ).toBe( 3 );
					expect( doc.coverage.XMLAttributes[ "branches-covered" ] ).toBe( 1 );
					expect( doc.coverage.XMLAttributes[ "branch-rate" ] ).toBe( 0.3333 );

					var line = xmlSearch( doc, "//class/lines/line[@number='3']" )[ 1 ];
					expect( line.XMLAttributes[ "branch" ] ).toBe( "true" );
					expect( line.XMLAttributes[ "condition-coverage" ] ).toBe( "33% (1/3)" );
					expect( arrayLen( line.conditions.XMLChildren ) ).toBe( 3 );
					expect( line.conditions.XMLChildren[ 1 ].XMLAttributes[ "coverage" ] ).toBe( "100%" );
					expect( line.conditions.XMLChildren[ 2 ].XMLAttributes[ "coverage" ] ).toBe( "0%" );
					expect( xmlSearch( doc, "//class/lines/line[@number='5']" )[ 1 ].XMLAttributes[ "branch" ] ).toBe( "false" );
				} );

				it( "keeps the Cobertura branch figures at zero when the data has none", function(){
					var doc = xmlParse(
						new system.coverage.cobertura.Cobertura().generateXML( variables.lineOnly )
					);

					expect( doc.coverage.XMLAttributes[ "branches-valid" ] ).toBe( 0 );
					expect( doc.coverage.XMLAttributes[ "branch-rate" ] ).toBe( 0 );
				} );

				it( "writes BRDA records and the branch totals to the LCOV file", function(){
					var lines = listToArray(
						new system.coverage.lcov.Lcov().generate( variables.coverage ),
						chr( 10 )
					);

					expect( lines ).toInclude( "BRDA:3,0,0,2" );
					expect( lines ).toInclude( "BRDA:3,0,1,0" );
					expect( lines ).toInclude( "BRDA:3,0,2,0" );
					expect( lines ).toInclude( "BRF:3" );
					expect( lines ).toInclude( "BRH:1" );
					expect( lines ).toInclude( "DA:3,2" );
				} );

				it( "writes no branch records to the LCOV file when the data has none", function(){
					var lcov = new system.coverage.lcov.Lcov().generate( variables.lineOnly );

					expect( lcov ).notToInclude( "BRDA" );
					expect( lcov ).notToInclude( "BRF" );
				} );

				it( "writes the branches of a line to the SonarQube file", function(){
					var doc = xmlParse(
						new system.coverage.sonarQube.SonarQube().generateXML( variables.coverage )
					);
					var line = xmlSearch( doc, "//lineToCover[@lineNumber='3']" )[ 1 ];

					expect( line.XMLAttributes[ "branchesToCover" ] ).toBe( 3 );
					expect( line.XMLAttributes[ "coveredBranches" ] ).toBe( 1 );
					expect(
						structKeyExists(
							xmlSearch( doc, "//lineToCover[@lineNumber='5']" )[ 1 ].XMLAttributes,
							"branchesToCover"
						)
					).toBeFalse();
				} );

				it( "adds the branch totals to the stats", function(){
					var stats = new system.coverage.stats.CoverageStats().generateStats( variables.coverage );

					expect( stats.hasBranchCoverage ).toBeTrue();
					expect( stats.totalBranches ).toBe( 3 );
					expect( stats.totalCoveredBranches ).toBe( 1 );
					expect( stats.percBranchCoverage ).toBeCloseTo( 1 / 3, 0.001 );
				} );

				it( "reports no branch coverage in the stats when the data has none", function(){
					var stats = new system.coverage.stats.CoverageStats().generateStats( variables.lineOnly );

					expect( stats.hasBranchCoverage ).toBeFalse();
					expect( stats.totalBranches ).toBe( 0 );
				} );

				it( "shows the branches of a file in the code browser", function(){
					var browser = new system.coverage.browser.CodeBrowser( { good : 85, bad : 50 } );
					var json    = deserializeJSON( browser.branchHitsFor( variables.coverage.branchData[ 1 ] ) );

					expect( json ).toHaveLength( 1 );
					expect( json[ 1 ][ 1 ] ).toBe( 3 );
					expect( json[ 1 ][ 2 ] ).toBe( 1 );
					expect( json[ 1 ][ 3 ] ).toBe( 3 );
					expect( json[ 1 ][ 4 ] ).toHaveLength( 3 );
					expect( json[ 1 ][ 4 ][ 3 ] ).toBe( [ "switch", "default", 0 ] );
					expect( deserializeJSON( browser.branchHitsFor( {} ) ) ).toBeEmpty();

					var group = browser.groupByFolder( variables.coverage )[ 1 ];
					expect( group.branchValid ).toBe( 3 );
					expect( group.branchCovered ).toBe( 1 );
				} );
			} );

			it( "shows no percentage for a file with no figures, and leaves it out of the counts", function(){
				var browser = new system.coverage.browser.CodeBrowser( { good : 85, bad : 50 } );
				var data    = queryNew(
					"filePath,relativeFilePath,filePathHash,numLines,numCoveredLines,numExecutableLines,percCoverage,compileError",
					"varchar,varchar,varchar,integer,integer,integer,double,varchar"
				);
				for ( var name in [ "Changed.cfc", "Tested.cfc" ] ) {
					var changed = name == "Changed.cfc";
					queryAddRow( data );
					querySetCell( data, "filePath", "/src/" & name );
					querySetCell( data, "relativeFilePath", "/" & name );
					querySetCell( data, "filePathHash", name );
					querySetCell( data, "numLines", 4 );
					querySetCell( data, "numCoveredLines", changed ? 0 : 1 );
					querySetCell( data, "numExecutableLines", changed ? 0 : 2 );
					querySetCell( data, "percCoverage", changed ? 1 : 0.5 );
					querySetCell( data, "compileError", "" );
				}
				var unmeasured = { "/src/Changed.cfc" : true };
				prepareMock( browser ).$property(
					propertyName  = "analysis",
					propertyScope = "variables",
					mock          = { unmeasured : unmeasured }
				);

				var counts = browser.toneCounts( data );
				expect( counts.good + counts.mid + counts.bad ).toBe( 1 );
				var files = browser.groupByFolder( data )[ 1 ].files;
				expect( files[ 2 ].name ).toBe( "Changed.cfc" );
				expect( files[ 2 ].measured ).toBeFalse();

				var stats = new system.coverage.stats.CoverageStats().generateStats( data, unmeasured );
				expect( valueList( stats.qryFilesBestCoverage.relativeFilePath ) ).toBe( "/Tested.cfc" );
				expect( stats.numFiles ).toBe( 2 );
			} );

			it( "renders the pages of a file with no figures without a percentage", function(){
				var folder = replace( getTempDirectory(), "\", "/", "all" ) & "/" & createUUID() & "/";
				directoryCreate( folder );
				var source = folder & "Changed.cfc";
				fileWrite( source, "component {}" );
				var data = queryNew(
					"filePath,relativeFilePath,filePathHash,numLines,numCoveredLines,numExecutableLines,percCoverage,lineData,compileError",
					"varchar,varchar,varchar,integer,integer,integer,double,object,varchar"
				);
				queryAddRow( data );
				querySetCell( data, "filePath", source );
				querySetCell( data, "relativeFilePath", "/Changed.cfc" );
				querySetCell( data, "filePathHash", "a" );
				querySetCell( data, "numLines", 1 );
				querySetCell( data, "numCoveredLines", 0 );
				querySetCell( data, "numExecutableLines", 0 );
				querySetCell( data, "percCoverage", 1 );
				querySetCell( data, "compileError", "" );
				data[ "lineData" ][ 1 ] = {};

				var notMeasured       = {};
				notMeasured[ source ] = [ { line : 1, reason : "stale-source" } ];
				var unmeasured        = {};
				unmeasured[ source ]  = true;

				new system.coverage.browser.CodeBrowser( { good : 85, bad : 50 } ).generateBrowser(
					data,
					new system.coverage.stats.CoverageStats().generateStats( data, unmeasured ),
					folder & "report",
					{ notMeasured : notMeasured, unmeasured : unmeasured }
				);

				var index = fileRead( folder & "report/index.html" );
				var page  = fileRead( folder & "report/Changed.cfc.html" );
				expect( index ).toInclude( "1 not measured" );
				expect( index ).notToInclude( "100.0%" );
				expect( page ).toInclude( "Not measured" );
				expect( page ).notToInclude( "100.0%" );

				directoryDelete( folder, true );
			} );

			it( "explains every reason the analysis can give", function(){
				var browser = new system.coverage.browser.CodeBrowser( { good : 85, bad : 50 } );
				for (
					var reason in [
						"not-probed",
						"expression-too-long",
						"recorder-blocked"
					]
				) {
					expect( browser.notMeasuredReason( reason ) ).notToBe( reason );
				}
				expect(
					browser.notMeasuredText( [
						{
							line   : 1,
							reason : "not-instrumented",
							text   : "compiled early"
						}
					] )
				).toBe( "compiled early" );
			} );
		} );
	}

	private string function getFixtureDir(){
		return expandPath( "/tests/resources/coverage" ).replace( "\", "/", "all" ) & "/";
	}

	private struct function getFileRow( required query qryData, required string relativeFilePath ){
		for ( var row in arguments.qryData ) {
			if ( row.relativeFilePath == arguments.relativeFilePath ) {
				return row;
			}
		}

		throw( message = "No coverage data row found for [#arguments.relativeFilePath#]" );
	}

}
