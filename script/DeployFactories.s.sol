// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.30;

// Preprocessor factories
import {ArgmaxFactory} from "../src/core/standalone/preprocessors/factories/ArgmaxFactory.sol";
import {
    IdentityPreprocessorFactory
} from "../src/core/standalone/preprocessors/factories/IdentityPreprocessorFactory.sol";
import {TernaryToBinaryFactory} from "../src/core/standalone/preprocessors/factories/TernaryToBinaryFactory.sol";
import {ThresholdFactory} from "../src/core/standalone/preprocessors/factories/ThresholdFactory.sol";

// BaseFn factories
import {CGBMFactory} from "../src/core/standalone/basefns/factories/CGBMFactory.sol";
import {DGBMFactory} from "../src/core/standalone/basefns/factories/DGBMFactory.sol";

// Transform factories
import {BoundedFactory} from "../src/core/standalone/transforms/factories/BoundedFactory.sol";
import {UnboundedFactory} from "../src/core/standalone/transforms/factories/UnboundedFactory.sol";

// Composer factories
import {WeightedSumFactory} from "../src/core/composite/composers/factories/WeightedSumFactory.sol";

// GroupFn factories
import {ContinuousAllocationFactory} from "../src/core/group/groupfns/factories/ContinuousAllocationFactory.sol";
import {DiscreteAllocationFactory} from "../src/core/group/groupfns/factories/DiscreteAllocationFactory.sol";
import {DominanceFactory} from "../src/core/group/groupfns/factories/DominanceFactory.sol";
import {RelativeDominanceFactory} from "../src/core/group/groupfns/factories/RelativeDominanceFactory.sol";

// GroupTransform factories
import {GMNormalizeFactory} from "../src/core/group/transforms/factories/GMNormalizeFactory.sol";
import {SoftmaxFactory} from "../src/core/group/transforms/factories/SoftmaxFactory.sol";

// Core beacon factories
import {CompositeBeaconFactory} from "../src/core/composite/CompositeBeaconFactory.sol";
import {GroupManagerFactory} from "../src/core/group/GroupManagerFactory.sol";
import {IdentityBeaconFactory} from "../src/core/identity/IdentityBeaconFactory.sol";
import {StandaloneBeaconFactory} from "../src/core/standalone/StandaloneBeaconFactory.sol";

// Verifier factory
import {ECDSAVerifierFactory} from "../src/verifiers/ECDSA/ECDSAVerifierFactory.sol";

import {Script} from "forge-std/Script.sol";
import {console} from "forge-std/console.sol";

contract DeployFactories is Script {
    function run() public {
        vm.startBroadcast();

        // Preprocessor factories
        IdentityPreprocessorFactory ipf = new IdentityPreprocessorFactory();
        console.log("IdentityPreprocessorFactory:", address(ipf));

        ArgmaxFactory af = new ArgmaxFactory();
        console.log("ArgmaxFactory:", address(af));

        ThresholdFactory tf = new ThresholdFactory();
        console.log("ThresholdFactory:", address(tf));

        TernaryToBinaryFactory ttbf = new TernaryToBinaryFactory();
        console.log("TernaryToBinaryFactory:", address(ttbf));

        // BaseFn factories
        CGBMFactory cgbmf = new CGBMFactory();
        console.log("CGBMFactory:", address(cgbmf));

        DGBMFactory dgbmf = new DGBMFactory();
        console.log("DGBMFactory:", address(dgbmf));

        // Transform factories
        BoundedFactory bf = new BoundedFactory();
        console.log("BoundedFactory:", address(bf));

        UnboundedFactory uf = new UnboundedFactory();
        console.log("UnboundedFactory:", address(uf));

        // Composer factories
        WeightedSumFactory wsf = new WeightedSumFactory();
        console.log("WeightedSumFactory:", address(wsf));

        // GroupFn factories
        DominanceFactory df = new DominanceFactory();
        console.log("DominanceFactory:", address(df));

        RelativeDominanceFactory rdf = new RelativeDominanceFactory();
        console.log("RelativeDominanceFactory:", address(rdf));

        ContinuousAllocationFactory caf = new ContinuousAllocationFactory();
        console.log("ContinuousAllocationFactory:", address(caf));

        DiscreteAllocationFactory daf = new DiscreteAllocationFactory();
        console.log("DiscreteAllocationFactory:", address(daf));

        // GroupTransform factories
        SoftmaxFactory sf = new SoftmaxFactory();
        console.log("SoftmaxFactory:", address(sf));

        GMNormalizeFactory gmnf = new GMNormalizeFactory();
        console.log("GMNormalizeFactory:", address(gmnf));

        // Core beacon factories
        IdentityBeaconFactory ibf = new IdentityBeaconFactory();
        console.log("IdentityBeaconFactory:", address(ibf));

        StandaloneBeaconFactory sbf = new StandaloneBeaconFactory();
        console.log("StandaloneBeaconFactory:", address(sbf));

        CompositeBeaconFactory cbf = new CompositeBeaconFactory();
        console.log("CompositeBeaconFactory:", address(cbf));

        GroupManagerFactory gmf = new GroupManagerFactory();
        console.log("GroupManagerFactory:", address(gmf));

        // Verifier factory
        ECDSAVerifierFactory evf = new ECDSAVerifierFactory();
        console.log("ECDSAVerifierFactory:", address(evf));

        vm.stopBroadcast();
    }
}
