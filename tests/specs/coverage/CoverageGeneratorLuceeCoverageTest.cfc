/**
 * This tests the lucee-coverage provider. It needs Lucee started with the lucee-coverage
 * bundle's execution log on, so the specs that need it skip elsewhere.
 */
component extends="testbox.system.BaseSpec" {

	function run(){
		var available = new system.coverage.data.CoverageGeneratorLuceeCoverage().isProviderAvailable();

		describe( "CoverageGeneratorLuceeCoverage", function(){
			it( "can init", function(){
				expect( new system.coverage.data.CoverageGeneratorLuceeCoverage() ).toBeComponent();
			} );

			it(
				title = "is not available on an engine other than Lucee",
				body  = function(){
					expect( available ).toBeFalse();
				},
				skip = server.keyExists( "lucee" )
			);

			it(
				title = "records the lines of a template that ran and lists those that did not",
				body  = function(){
					var model   = new system.coverage.data.CoverageGeneratorLuceeCoverage();
					var fixture = expandPath( "/tests/resources/coverage/LuceeCoverage.cfm" );
					model.isProviderAvailable();

					model.beginCapture();
					include "/tests/resources/coverage/LuceeCoverage.cfm";
					model.endCapture( true );
					var lines = model.getLineMetricsMap( fixture );
					model.endCapture();

					// Line 6 is the branch that never runs, line 4 the one that does
					expect( lines[ 4 ] ).toBeGT( 0, "the branch that ran is covered" );
					expect( lines[ 6 ] ).toBe( 0, "the branch that did not run is executable and not covered" );
				},
				skip = !available
			);
		} );
	}

}
