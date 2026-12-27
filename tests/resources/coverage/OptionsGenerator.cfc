/**
 * A coverage provider of a project's own, which keeps what it was built with.
 */
component extends="testbox.system.coverage.data.CoverageGenerator" {

	function init( struct options = {} ){
		super.init();
		variables.givenOptions = arguments.options;
		return this;
	}

	struct function getGivenOptions(){
		return variables.givenOptions;
	}

}
