/**
 * This tests what a coverage provider tells about its analysis (what it could not measure, how the branches were analysed),
 * the lucee-coverage provider that asks the lucee-coverage analysis for its lines and branches, how the code browser shows it,
 * and a check of the shape of the decisions a provider answers (the contract with lucee-coverage).
 */
component extends="testbox.system.BaseSpec" {

	function run(){
		var isLucee   = server.keyExists( "lucee" );
		var available = isLucee && new system.coverage.data.CoverageGeneratorLuceeCoverage().isProviderAvailable();

		describe( "A coverage provider", function(){
			it( "tells nothing about its analysis unless it knows", function(){
				var model = new system.coverage.data.CoverageGenerator();

				expect( model.getBranchesNotMeasured() ).toBeEmpty();
				expect( model.getAnalysisInfo() ).toBeEmpty();
				expect( model.getPartialLines() ).toBeEmpty();
			} );
		} );

		describe( "CoverageGeneratorLuceeCoverage with the lucee-coverage analysis", function(){
			beforeEach( function(){
				variables.model    = new system.coverage.data.CoverageGeneratorLuceeCoverage();
				variables.analyser = createStub()
					.$( "lines", { "3" : 2, "5" : 0 } )
					.$(
						"branches",
						[
							{
								kind    : "if",
								line    : 3,
								reached : 2,
								arms    : [
									{ label : "then", hits : 2, measurable : true },
									{ label : "else", hits : 0, measurable : true }
								],
								spans : []
							}
						]
					)
					.$( "getBranchesNotMeasured", [ { line : 9, reason : "jump-count-mismatch" } ] )
					.$(
						"partialLines",
						[
							{
								line       : 3,
								reason     : "statements-not-run",
								statements : 2,
								notRun     : 1
							}
						]
					);
				prepareMock( variables.model );
				variables.model.$property(
					propertyName  = "analyser",
					propertyScope = "variables",
					mock          = variables.analyser
				);
				variables.model.$property(
					propertyName  = "capabilities",
					propertyScope = "variables",
					mock          = {
						branches          : true,
						partialLines      : true,
						expressions       : true,
						analysis          : "java",
						lucee             : "8.0.0.310",
						version           : "1.2.3",
						expressionsReason : "",
						limits            : []
					}
				);
			} );

			it(
				title = "answers the lines from the analysis, as the integers the base class reads",
				body  = function(){
					var lines = model.getLineMetricsMap( "/src/Calc.cfc" );

					expect( lines ).toHaveLength( 2 );
					expect( lines[ javacast( "int", 3 ) ] ).toBe( 2 );
					expect( lines[ javacast( "int", 5 ) ] ).toBe( 0 );
					expect( analyser.$callLog().lines[ 1 ][ 1 ] ).toBe( "/src/Calc.cfc" );
				},
				skip = !isLucee
			);

			it(
				title = "answers the decisions from the analysis",
				body  = function(){
					var decisions = model.getBranchDecisions( "/src/Calc.cfc" );

					expect( decisions ).toHaveLength( 1 );
					expect( decisions[ 1 ].kind ).toBe( "if" );
					expect( decisions[ 1 ].arms[ 2 ].hits ).toBe( 0 );
				},
				skip = !isLucee
			);

			it(
				title = "keeps what the analysis could not measure, by file",
				body  = function(){
					model.getLineMetricsMap( "/src/Calc.cfc" );

					expect( model.getBranchesNotMeasured() ).toHaveKey( "/src/Calc.cfc" );
					expect( model.getBranchesNotMeasured()[ "/src/Calc.cfc" ] ).toBe( [ { line : 9, reason : "jump-count-mismatch" } ] );
				},
				skip = !isLucee
			);

			it(
				title = "keeps the lines where only some of the statements ran, by file",
				body  = function(){
					model.getLineMetricsMap( "/src/Calc.cfc" );

					expect( model.getPartialLines() ).toHaveKey( "/src/Calc.cfc" );
					expect( model.getPartialLines()[ "/src/Calc.cfc" ][ 1 ].notRun ).toBe( 1 );
				},
				skip = !isLucee
			);

			it(
				title = "asks for no partial lines of an agent that does not know them",
				body  = function(){
					model.$property(
						propertyName  = "capabilities",
						propertyScope = "variables",
						mock          = { branches : true }
					);
					model.getLineMetricsMap( "/src/Calc.cfc" );

					expect( model.getPartialLines() ).toBeEmpty();
					expect( analyser.$callLog().partialLines ).toBeEmpty();
				},
				skip = !isLucee
			);

			it(
				title = "treats a page the analysis cannot read as having no lines",
				body  = function(){
					var broken = createStub().$(
						method         = "lines",
						throwException = true,
						throwType      = "lucee.coverage.page",
						throwMessage   = "does not compile"
					);
					model.$property(
						propertyName  = "analyser",
						propertyScope = "variables",
						mock          = broken
					);

					expect( model.getLineMetricsMap( "/src/Broken.cfc" ) ).toBeEmpty();
				},
				skip = !isLucee
			);

			it(
				title = "leaves a file out as a whole, with the reason the analysis gives, when it has no lines for it",
				body  = function(){
					var stale = createStub()
						.$(
							method         = "lines",
							throwException = true,
							throwType      = "lucee.coverage.page",
							throwMessage   = "source changed"
						)
						.$( "getBranchesNotMeasured", [ { line : 1, reason : "stale-source" } ] );
					model.$property(
						propertyName  = "analyser",
						propertyScope = "variables",
						mock          = stale
					);

					model.getLineMetricsMap( "/src/Stale.cfc" );

					expect( model.getBranchesNotMeasured()[ "/src/Stale.cfc" ] ).toBe( [ { line : 1, reason : "stale-source" } ] );
				},
				skip = !isLucee
			);

			it(
				title = "says the page is unavailable when the analysis gives no reason, or cannot answer, for a file it has no lines for",
				body  = function(){
					var silent = createStub()
						.$(
							method         = "lines",
							throwException = true,
							throwType      = "lucee.coverage.page",
							throwMessage   = "unknown"
						)
						.$( "getBranchesNotMeasured", [] );
					var failing = createStub()
						.$(
							method         = "lines",
							throwException = true,
							throwType      = "lucee.coverage.page",
							throwMessage   = "unknown"
						)
						.$(
							method         = "getBranchesNotMeasured",
							throwException = true,
							throwType      = "lucee.coverage.page",
							throwMessage   = "unknown"
						);

					model.$property(
						propertyName  = "analyser",
						propertyScope = "variables",
						mock          = silent
					);
					model.getLineMetricsMap( "/src/Silent.cfc" );
					model.$property(
						propertyName  = "analyser",
						propertyScope = "variables",
						mock          = failing
					);
					model.getLineMetricsMap( "/src/Failing.cfc" );

					var left = model.getBranchesNotMeasured();
					expect( left[ "/src/Silent.cfc" ] ).toBe( [ { line : 1, reason : "page-unavailable" } ] );
					expect( left[ "/src/Failing.cfc" ] ).toBe( [ { line : 1, reason : "page-unavailable" } ] );
				},
				skip = !isLucee
			);

			it(
				title = "says which analysis ran, from the capabilities",
				body  = function(){
					var info = model.getAnalysisInfo();

					expect( info.provider ).toBe( "lucee-coverage" );
					expect( info.analysis ).toBe( "java" );
					expect( info.lucee ).toBe( "8.0.0.310" );
					expect( info.version ).toBe( "1.2.3" );
					expect( info.expressions ).toBeTrue();
					expect( model.supportsBranchCoverage() ).toBeTrue();
				},
				skip = !isLucee
			);

			it(
				title = "has line figures only, and says why, when the lucee-coverage analysis is not mapped",
				body  = function(){
					var plain = new system.coverage.data.CoverageGeneratorLuceeCoverage();
					var info  = plain.getAnalysisInfo();

					expect( plain.supportsBranchCoverage() ).toBeFalse();
					expect( plain.getBranchDecisions( "/src/Calc.cfc" ) ).toBeEmpty();
					expect( info.branches ).toBeFalse();
					expect( info.expressionsReason ).toBe( "analysis-not-mapped" );
				},
				skip = !isLucee
			);
		} );

		describe( "The coverage browser tells what it was given", function(){
			beforeEach( function(){
				variables.browser = new system.coverage.browser.CodeBrowser( { "good" : 85, "bad" : 50 } );
			} );

			it( "has no partial lines to describe before a run", function(){
				var model = new system.coverage.browser.CodeBrowser( {} );
				expect( deserializeJSON( model.partialLinesFor( "/src/Calc.cfc" ) ) ).toBeEmpty();
			} );

			it( "describes the analysis in one line", function(){
				var line = browser.analysisLine( {
					provider          : "lucee-coverage",
					analysis          : "java",
					lucee             : "8.0.0.310",
					version           : "1.2.3",
					expressions       : true,
					expressionsReason : "",
					limits            : []
				} );

				expect( line ).toBe( "Branch analysis: java, Lucee 8.0.0.310, lucee-coverage 1.2.3" );
			} );

			it( "says why only statement branches are counted, and the limits that apply", function(){
				var line = browser.analysisLine( {
					analysis          : "java",
					expressions       : false,
					expressionsReason : "agent-not-started-with-expressions",
					limits            : [ "ternary-spans" ]
				} );

				expect( line ).toInclude( "Statement branches only: the agent was not started with =expressions" );
				expect( line ).toInclude( "Limits: ternary-spans" );
			} );

			it( "says that only lines are counted when the analysis is not there", function(){
				var line = browser.analysisLine( {
					branches          : false,
					expressions       : false,
					expressionsReason : "analysis-not-mapped"
				} );

				expect( line ).toInclude( "Line coverage only" );
				expect( line ).toInclude( "map /luceecoverage" );
			} );

			it( "says nothing when the provider told nothing", function(){
				expect( browser.analysisLine( {} ) ).toBe( "" );
			} );

			it( "says nothing about the counting when the provider states nothing", function(){
				expect( browser.analysisNotes( {} ) ).toBeEmpty();
				expect( browser.hasExactCounts( {} ) ).toBeTrue();
			} );

			it( "explains what the provider says about how it counts, and ignores a quirk it does not know", function(){
				var notes = browser.analysisNotes( {
					pseudoConstructorLogged : false,
					recorder                : "blocked",
					quirks                  : [ "static-blocks-unlogged", "a-future-word" ]
				} );
				expect( notes ).toHaveLength( 3 );
				expect( notes[ 1 ] ).toInclude( "outside its functions" );
				expect( notes[ 2 ] ).toInclude( "blocked" );
				expect( notes[ 3 ] ).toInclude( "static block" );
				expect( browser.analysisNotes( { pseudoConstructorLogged : true, recorder : "ok" } ) ).toBeEmpty();
			} );

			it( "knows when a provider's hit counts can be low", function(){
				expect( browser.hasExactCounts( { exactCounts : false } ) ).toBeFalse();
				expect( browser.hasExactCounts( { exactCounts : true } ) ).toBeTrue();
			} );

			it( "explains a reason in words and passes an unknown one through", function(){
				expect( browser.notMeasuredReason( "jump-count-mismatch" ) ).toInclude( "other jumps" );
				expect( browser.notMeasuredReason( "something-new" ) ).toBe( "something-new" );
				expect( browser.notMeasuredReason( "stale-source" ) ).toInclude( "changed" );
				expect( browser.notMeasuredReason( "page-unavailable" ) ).toInclude( "could not be read" );
			} );

			it( "words a whole file left out without a line number", function(){
				var text = browser.notMeasuredText( [
					{
						line   : 1,
						reason : "stale-source",
						text   : browser.notMeasuredReason( "stale-source" )
					},
					{
						line   : 7,
						reason : "string-expression",
						text   : browser.notMeasuredReason( "string-expression" )
					}
				] );

				expect( text ).toStartWith( "the file changed" );
				expect( text ).toInclude( "; line 7, an expression inside a string" );
			} );

			it(
				title = "shows the analysis and what was left out on the index and on the page of the file",
				body  = function(){
					var out = getTempDirectory() & "tb-cov-#createUUID()#/";
					var src = getTempDirectory() & "tb-cov-src-#createUUID()#/";
					directoryCreate( src );
					fileWrite( src & "Calc.cfc", "a" & chr( 10 ) & "b" & chr( 10 ) & "c" );
					fileWrite( src & "Other.cfc", "a" );

					var qry = queryNew(
						"filePath,relativeFilePath,filePathHash,numLines,numCoveredLines,numExecutableLines,percCoverage,lineData,compileError",
						"varchar,varchar,varchar,integer,integer,integer,double,object,varchar"
					);
					for ( var name in [ "Calc.cfc", "Other.cfc" ] ) {
						addRow(
							qry,
							{
								filePath           : src & name,
								relativeFilePath   : "/" & name,
								filePathHash       : name,
								numLines           : 1,
								numCoveredLines    : 1,
								numExecutableLines : 1,
								percCoverage       : 1,
								lineData           : { "1" : 1 },
								compileError       : ""
							}
						);
					}
					var stats = {
						numFiles             : 2,
						percTotalCoverage    : 1,
						totalCoveredLines    : 2,
						totalExecutableLines : 2
					};
					var notMeasured                 = {};
					notMeasured[ src & "Calc.cfc" ] = [
						{ line : 3, reason : "jump-count-mismatch" },
						{ line : 2, reason : "string-expression" }
					];
					var partial                 = {};
					partial[ src & "Calc.cfc" ] = [
						{
							line       : 1,
							reason     : "statements-not-run",
							statements : 2,
							notRun     : 1
						}
					];

					try {
						browser.generateBrowser(
							qry,
							stats,
							out,
							{
								info : {
									analysis    : "java",
									lucee       : "8.0.0.310",
									expressions : true
								},
								notMeasured : notMeasured,
								partial     : partial
							}
						);
						var index = plainHtml( fileRead( out & "index.html" ) );
						var calc  = plainHtml( fileRead( out & "Calc.cfc.html" ) );
						var other = plainHtml( fileRead( out & "Other.cfc.html" ) );

						expect( index ).toInclude( "Branch analysis: java, Lucee 8.0.0.310" );
						expect( index ).toInclude( "Left out of the branch figures in 1 file" );
						expect( index ).toInclude( "line 2, an expression inside a string is not measured; line 3, the compiled code" );
						expect( calc ).toInclude( "Left out of the branch figures:" );
						expect( calc ).toInclude( "line 2, an expression inside a string" );
						expect( other ).notToInclude( "Left out of the branch figures" );
						// The lines where only some of the statements ran travel to the page as line, statements, not run
						expect( calc ).toInclude( "partial: [[1,2,1]]" );
						expect( other ).toInclude( "partial: []" );
						// A provider that does not say what its columns count is read as UTF-16
						expect( calc ).toInclude( "offsetUnit: ""utf16""" );
						// ... and the legend explains the marker only on the page that has one
						expect( calc ).toInclude( "some statements of the line never ran" );
						expect( other ).notToInclude( "some statements of the line never ran" );
					} finally {
						directoryDelete( out, true );
						directoryDelete( src, true );
					}
				}
			);
		} );

		describe( "The coverage browser with a provider that counts code points, and a file it has no figures for", function(){
			it(
				title = "tells the page what the columns count and says a whole file was left out",
				body  = function(){
					var browser = new system.coverage.browser.CodeBrowser( { "good" : 85, "bad" : 50 } );
					var out     = getTempDirectory() & "tb-cov-#createUUID()#/";
					var src     = getTempDirectory() & "tb-cov-src-#createUUID()#/";
					directoryCreate( src );
					fileWrite( src & "Emoji.cfc", "x = ""😀"" ? 1 : 2" );

					var qry = queryNew(
						"filePath,relativeFilePath,filePathHash,numLines,numCoveredLines,numExecutableLines,percCoverage,lineData,compileError",
						"varchar,varchar,varchar,integer,integer,integer,double,object,varchar"
					);
					addRow(
						qry,
						{
							filePath           : src & "Emoji.cfc",
							relativeFilePath   : "/Emoji.cfc",
							filePathHash       : "e",
							numLines           : 1,
							numCoveredLines    : 0,
							numExecutableLines : 0,
							percCoverage       : 0,
							lineData           : {},
							compileError       : ""
						}
					);
					var notMeasured                  = {};
					notMeasured[ src & "Emoji.cfc" ] = [ { line : 1, reason : "stale-source" } ];

					try {
						browser.generateBrowser(
							qry,
							{
								numFiles             : 1,
								percTotalCoverage    : 0,
								totalCoveredLines    : 0,
								totalExecutableLines : 0
							},
							out,
							{
								info        : { analysis : "native", offsetUnit : "codepoint" },
								notMeasured : notMeasured,
								partial     : {}
							}
						);

						expect( fileRead( out & "Emoji.cfc.html" ) ).toInclude( "offsetUnit: ""codepoint""" );
						expect( fileRead( out & "Emoji.cfc.html" ) ).toInclude( "Left out of the branch figures:" );
						expect( fileRead( out & "Emoji.cfc.html" ) ).toInclude( "the file changed after it was measured" );
						expect( fileRead( out & "index.html" ) ).toInclude( "the file changed after it was measured" );
					} finally {
						directoryDelete( out, true );
						directoryDelete( src, true );
					}
				}
			);

			it(
				title = "says which unit the span columns use, UTF-16 unless the analysis says otherwise",
				skip  = !isLucee,
				body  = function(){
					var model = new system.coverage.data.CoverageGeneratorLuceeCoverage();
					prepareMock( model );
					model.$property(
						propertyName  = "analyser",
						propertyScope = "variables",
						mock          = createStub()
					);

					model.$property(
						propertyName  = "capabilities",
						propertyScope = "variables",
						mock          = { branches : true }
					);
					expect( model.getAnalysisInfo().offsetUnit ).toBe( "utf16" );

					model.$property(
						propertyName  = "capabilities",
						propertyScope = "variables",
						mock          = { branches : true, offsetUnit : "codepoint" }
					);
					expect( model.getAnalysisInfo().offsetUnit ).toBe( "codepoint" );
				}
			);

			it(
				title = "passes on what the analysis states about how it counts, and only that",
				skip  = !isLucee,
				body  = function(){
					var model = new system.coverage.data.CoverageGeneratorLuceeCoverage();
					prepareMock( model );
					model.$property(
						propertyName  = "analyser",
						propertyScope = "variables",
						mock          = createStub()
					);

					model.$property(
						propertyName  = "capabilities",
						propertyScope = "variables",
						mock          = { branches : true }
					);
					var bare = model.getAnalysisInfo();
					expect( bare ).notToHaveKey( "exactCounts" );
					expect( bare ).notToHaveKey( "pseudoConstructorLogged" );
					expect( bare.quirks ).toBeEmpty();

					model.$property(
						propertyName  = "capabilities",
						propertyScope = "variables",
						mock          = {
							branches                : true,
							exactCounts             : false,
							pseudoConstructorLogged : true,
							quirks                  : [ "static-blocks-unlogged" ]
						}
					);
					var info = model.getAnalysisInfo();
					expect( info.exactCounts ).toBeFalse();
					expect( info.pseudoConstructorLogged ).toBeTrue();
					expect( info.quirks ).toBe( [ "static-blocks-unlogged" ] );
				}
			);
		} );

		describe( "The decisions of a provider follow the contract", function(){
			it( "accepts decisions that are well formed", function(){
				expect( violations( validDecisions(), validSource() ) ).toBeEmpty();
			} );

			it( "refuses a decision of an unknown kind or without a line", function(){
				var d = validDecisions();
				d[ 1 ].kind = "maybe";
				structDelete( d[ 1 ], "line" );

				var found = violations( d, validSource() );

				expect( found.toList() ).toInclude( "kind" );
				expect( found.toList() ).toInclude( "line" );
			} );

			it( "refuses an arm without a label or with negative hits", function(){
				var d = validDecisions();
				d[ 1 ].arms[ 1 ].hits = -2;
				structDelete( d[ 1 ].arms[ 2 ], "label" );

				var found = violations( d, validSource() ).toList();

				expect( found ).toInclude( "hits" );
				expect( found ).toInclude( "label" );
			} );

			it( "refuses a span outside of the file, or an empty one", function(){
				var d = validDecisions();
				d[ 1 ].spans[ 1 ].to.line = 40;

				expect( violations( d, validSource() ).toList() ).toInclude( "outside" );

				d = validDecisions();
				d[ 1 ].spans[ 1 ].to.column = d[ 1 ].spans[ 1 ].from.column;

				expect( violations( d, validSource() ).toList() ).toInclude( "empty" );
			} );

			it( "refuses a span that starts or ends on a blank or in a comment", function(){
				var d = validDecisions();
				// the blank after "big" is now inside the span
				d[ 1 ].spans[ 1 ].to.column = d[ 1 ].spans[ 1 ].to.column + 1;

				expect( violations( d, validSource() ).toList() ).toInclude( "blank" );

				d = validDecisions();
				d[ 1 ].spans[ 2 ].to.column = 200;
				var found = violations( d, validSource() ).toList();
				expect( found ).toInclude( "outside" );

				var commented = validDecisions();
				commented[ 1 ].spans[ 2 ].from = { line : 2, column : 31 };
				commented[ 1 ].spans[ 2 ].to = { line : 2, column : 33 };

				expect( violations( commented, validSource() ).toList() ).toInclude( "comment" );
			} );

			it( "refuses spans of one decision that overlap", function(){
				var d = validDecisions();
				d[ 1 ].spans[ 2 ].from = { line : 2, column : 16 };

				expect( violations( d, validSource() ).toList() ).toInclude( "overlap" );
			} );

			it(
				title = "holds for what the lucee-coverage analysis answers for a file with expressions",
				body  = function(){
					var model   = new system.coverage.data.CoverageGeneratorLuceeCoverage();
					var fixture = expandPath( "/tests/resources/coverage/LuceeExpressions.cfm" );
					model.isProviderAvailable();

					model.beginCapture();
					include "/tests/resources/coverage/LuceeExpressions.cfm";
					model.endCapture( true );
					model.generateData( expandPath( "/tests/resources/coverage" ) );
					var decisions = model.getBranchDecisions( fixture );
					model.endCapture();

					// Without the analysis (not mapped) there is nothing to check here
					if ( !model.supportsBranchCoverage() ) {
						return;
					}

					expect( decisions ).notToBeEmpty();
					expect( violations( decisions, fileRead( fixture ) ) ).toBeEmpty();
				},
				skip = !available
			);
		} );
	}

	/**
	 * The problems with decisions in the shape lucee-coverage's branches() answers (contract, "decision shape"): an array of the
	 * problems found, empty when it is well formed. A span is checked against the source: inside of it, not empty, not ending on a
	 * blank or a comment, and not overlapping another span of its decision.
	 *
	 * @decisions the decisions of one file
	 * @source    the source of that file
	 */
	private array function violations( required array decisions, required string source ){
		var found = [];
		var lines = listToArray(
			replace( arguments.source, chr( 13 ), "", "all" ),
			chr( 10 ),
			true
		);
		var kinds = "if,switch,loop,catch,and,or,ternary,elvis";

		for ( var d in arguments.decisions ) {
			if ( !structKeyExists( d, "kind" ) || !listFindNoCase( kinds, d.kind ) ) {
				found.append( "unknown kind" );
			}
			if ( !structKeyExists( d, "line" ) || !isNumeric( d.line ?: "" ) || d.line < 1 ) {
				found.append( "no line" );
			}
			for ( var arm in d.arms ?: [] ) {
				if ( !len( arm.label ?: "" ) ) {
					found.append( "arm without a label" );
				}
				if ( !structKeyExists( arm, "hits" ) || !isNumeric( arm.hits ) || arm.hits < 0 ) {
					found.append( "arm with hits below 0" );
				}
			}
			var taken = [];
			for ( var span in d.spans ?: [] ) {
				var f = span.from;
				var t = span.to;
				if (
					f.line < 1 || t.line > arrayLen( lines ) || t.line < f.line ||
					f.column < 1 || t.column > len( lines[ t.line ] ?: "" ) + 1
				) {
					found.append( "span outside of the file" );
					continue;
				}
				if ( f.line == t.line && t.column <= f.column ) {
					found.append( "empty span" );
					continue;
				}
				var text = "";
				if ( f.line == t.line ) {
					text = mid( lines[ f.line ], f.column, t.column - f.column );
				} else {
					text = mid(
						lines[ f.line ],
						f.column,
						len( lines[ f.line ] )
					);
					for ( var l = f.line + 1; l < t.line; l++ ) {
						text &= chr( 10 ) & lines[ l ];
					}
					text &= chr( 10 ) & left( lines[ t.line ], t.column - 1 );
				}
				if ( reFind( "^\s|\s$", text ) ) {
					found.append( "span starts or ends on a blank" );
				}
				if ( reFind( "(//[^" & chr( 10 ) & "]*|/\*.*\*/)$", text ) ) {
					found.append( "span ends with a comment" );
				}
				var key = {
					from : f.line * 100000 + f.column,
					to   : t.line * 100000 + t.column
				};
				for ( var other in taken ) {
					var nested = ( key.from >= other.from && key.to <= other.to ) || (
						other.from >= key.from && other.to <= key.to
					);
					if ( !nested && key.from < other.to && other.from < key.to ) {
						found.append( "spans overlap" );
					}
				}
				taken.append( key );
			}
		}
		return found;
	}

	private string function validSource(){
		return "a = 3;" & chr( 10 ) & "	b = a > 2 ? ""big"" : ""small""; // a ternary" & chr( 10 ) & "c = 1";
	}

	/**
	 * A ternary on line 2 of validSource(): the condition has two results, "big" and "small", each a span.
	 */
	private array function validDecisions(){
		return [
			{
				kind    : "ternary",
				line    : 2,
				reached : 1,
				arms    : [
					{ label : "then", hits : 1, measurable : true },
					{ label : "else", hits : 0, measurable : true }
				],
				spans : [
					{
						from : { line : 2, column : 14 },
						to   : { line : 2, column : 19 },
						hits : 1
					},
					{
						from : { line : 2, column : 22 },
						to   : { line : 2, column : 29 },
						hits : 0
					}
				]
			}
		];
	}

	/**
	 * Add one row from a struct, cell by cell: Lucee 5 reads a struct value in queryAddRow( query, struct ) as more than one cell
	 */
	private function addRow( required query qry, required struct row ){
		queryAddRow( arguments.qry );
		for ( var column in arguments.row ) {
			querySetCell( arguments.qry, column, arguments.row[ column ] );
		}
	}

	/**
	 * The text of an encoded page with the characters Lucee before 7 writes as numeric references put back
	 */
	private string function plainHtml( required string html ){
		var text = arguments.html;
		for (
			var pair in [
				[ "3a", ":" ],
				[ "3b", ";" ],
				[ "2f", "/" ],
				[ "2c", "," ],
				[ "3d", "=" ]
			]
		) {
			text = replace(
				text,
				"&##x" & pair[ 1 ] & ";",
				pair[ 2 ],
				"all"
			);
		}
		return text;
	}

}
